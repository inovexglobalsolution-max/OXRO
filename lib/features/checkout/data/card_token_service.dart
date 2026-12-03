import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:oxro/app/api/api_client.dart';
import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/features/checkout/data/card_network.dart';
import 'package:oxro/features/checkout/data/saved_card.dart';

class CardTokenService {
  CardTokenService._();

  static final CardTokenService instance = CardTokenService._();

  final ApiClient _client = ApiClient();

  /// Test hook: when set, tokenize/list do not hit network even if enabled.
  @visibleForTesting
  static Future<SavedCard> Function({
    required String number,
    required String expiryMonth,
    required String expiryYear,
    required String cvv,
    required String holderName,
    required String cardType,
  })?
  debugTokenize;
  @visibleForTesting
  static List<SavedCard>? debugSavedCards;

  Future<List<SavedCard>> list() async {
    if (!CustomerIdentity.networkEnabled || debugSavedCards != null) {
      return List<SavedCard>.from(debugSavedCards ?? const <SavedCard>[]);
    }
    try {
      final res = await _client.get(
        '/checkout/cards',
        headers: {'X-Customer-Id': CustomerIdentity.customerId},
      );
      if (res.statusCode != 200) return const <SavedCard>[];
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final list = body['cards'] as List<dynamic>? ?? const [];
      return list
          .map((e) => SavedCard.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return const <SavedCard>[];
    }
  }

  Future<SavedCard> tokenize({
    required String number,
    required String expiryMonth,
    required String expiryYear,
    required String cvv,
    required String holderName,
    required String cardType,
  }) async {
    if (debugTokenize != null) {
      return await debugTokenize!(
        number: number,
        expiryMonth: expiryMonth,
        expiryYear: expiryYear,
        cvv: cvv,
        holderName: holderName,
        cardType: cardType,
      );
    }
    if (!CustomerIdentity.networkEnabled) {
      // Offline test fallback: synthesize a saved card (no PAN stored).
      final digits = CardNetworkDetector.digitsOnly(number);
      final last4 = digits.length >= 4
          ? digits.substring(digits.length - 4)
          : digits;
      final network = CardNetworkDetector.detect(digits);
      return SavedCard(
        id: 'offline_${DateTime.now().millisecondsSinceEpoch}',
        network: network,
        last4: last4,
        cardType: cardType,
        tokenId: 'tok_offline_$last4',
      );
    }
    final digits = CardNetworkDetector.digitsOnly(number);
    final brand = CardNetworkDetector.detect(digits).label;
    final last4 = digits.length >= 4
        ? digits.substring(digits.length - 4)
        : digits;
    try {
      final res = await _client.post(
        '/checkout/cards/tokenize',
        headers: {'X-Customer-Id': CustomerIdentity.customerId},
        body: {
          'number': number,
          'expiryMonth': expiryMonth,
          'expiryYear': expiryYear,
          'cvv': cvv,
          'holderName': holderName,
          'cardType': cardType,
        },
      );
      debugPrint(
        'CardTokenService: brand=$brand last4=****$last4 status=${res.statusCode}',
      );
      if (res.statusCode != 201) {
        throw Exception(errorMessageFor(res));
      }
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final cardJson = j['card'] as Map<String, dynamic>? ?? j;
      return SavedCard.fromJson(cardJson);
    } on SocketException catch (e) {
      debugPrint(
        'CardTokenService: brand=$brand last4=****$last4 network=unreachable',
      );
      throw Exception(errorMessageForException(e));
    } on TimeoutException catch (e) {
      debugPrint(
        'CardTokenService: brand=$brand last4=****$last4 network=timeout',
      );
      throw Exception(errorMessageForException(e));
    }
  }

  static String errorMessageFor(dynamic res) {
    final statusCode = (res as dynamic).statusCode as int;
    String backendMessage = '';
    try {
      final j =
          jsonDecode((res as dynamic).body as String) as Map<String, dynamic>;
      backendMessage = (j['error'] as String?)?.trim() ?? '';
      final code = (j['code'] as String?)?.trim() ?? '';
      if (code.isNotEmpty) backendMessage = '$backendMessage ($code)';
    } catch (_) {}
    return switch (statusCode) {
      400 => backendMessage.isEmpty ? 'Invalid card details' : backendMessage,
      401 || 403 => 'Authentication failed. Please sign in again.',
      404 =>
        'Card saving is not available on the server yet — backend needs an update.',
      405 => 'Card saving endpoint is unavailable (method mismatch).',
      503 =>
        backendMessage.isEmpty
            ? 'Card saving is not configured on the server.'
            : backendMessage,
      502 || 504 => 'Could not reach the payment gateway.',
      >= 500 =>
        backendMessage.isEmpty
            ? 'Server error. Please try again.'
            : backendMessage,
      _ =>
        backendMessage.isEmpty
            ? 'Could not save card (HTTP $statusCode)'
            : backendMessage,
    };
  }

  static String errorMessageForException(Object e) {
    if (e is SocketException) {
      return 'Backend unavailable. Check your connection and retry.';
    }
    if (e is TimeoutException) {
      return 'Backend took too long to respond. Please retry.';
    }
    return 'Could not save card';
  }

  @visibleForTesting
  static void resetForTests() {
    debugTokenize = null;
    debugSavedCards = null;
  }
}
