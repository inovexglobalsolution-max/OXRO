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
  @visibleForTesting
  static Future<SavedCard> Function(String cardId)? debugSetDefault;
  @visibleForTesting
  static Future<void> Function(String cardId)? debugDelete;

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
      return debugTokenize!(
        number: number,
        expiryMonth: expiryMonth,
        expiryYear: expiryYear,
        cvv: cvv,
        holderName: holderName,
        cardType: cardType,
      );
    }
    if (!CustomerIdentity.networkEnabled) {
      final digits = number.replaceAll(RegExp(r'\s'), '');
      final suffix = digits.length >= 4
          ? digits.substring(digits.length - 4)
          : digits;
      final network = CardNetworkDetector.detect(digits);
      debugPrint(
        'CardTokenService.tokenize: offline tokenized brand=$network last4=$suffix',
      );
      final month = int.tryParse(expiryMonth) ?? 1;
      final yearRaw = int.tryParse(expiryYear) ?? 2030;
      final year = expiryYear.length == 2 ? 2000 + yearRaw : yearRaw;
      return SavedCard(
        id: 'offline_${DateTime.now().millisecondsSinceEpoch}',
        network: network,
        last4: suffix,
        cardType: cardType,
        tokenId: 'tok_offline_$suffix',
        paymentToken: 'tok_offline_$suffix',
        cardHolderName: holderName,
        expiryMonth: month,
        expiryYear: year,
        isDefault: false,
      );
    }
    final digits = number.replaceAll(RegExp(r'\s'), '');
    final last4 = digits.length >= 4
        ? digits.substring(digits.length - 4)
        : digits;
    final network = CardNetworkDetector.detect(digits);
    debugPrint('CardTokenService.tokenize: brand=$network last4=$last4');

    try {
      final res = await _client.post(
        '/checkout/cards/tokenize',
        headers: {'X-Customer-Id': CustomerIdentity.customerId},
        body: {
          'number': digits,
          'expiryMonth': expiryMonth,
          'expiryYear': expiryYear,
          'cvv': cvv,
          'holderName': holderName,
          'cardType': cardType,
        },
      );
      debugPrint(
        'CardTokenService.tokenize: status=${res.statusCode} body=${res.body}',
      );
      if (res.statusCode != 201) {
        throw Exception(errorMessageFor(res));
      }
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final card = (j['card'] ?? j) as Map<String, dynamic>;
      return SavedCard.fromJson(card);
    } on SocketException {
      throw Exception(
        'No internet connection. Check your network and try again.',
      );
    } on TimeoutException {
      throw Exception('Could not reach the payment gateway. Please try again.');
    } on FormatException {
      throw Exception('Server returned an invalid response.');
    } on Exception {
      rethrow;
    } catch (_) {
      throw Exception('Could not save card. Please try again.');
    }
  }

  Future<SavedCard> setDefault(String cardId) async {
    if (debugSetDefault != null) return debugSetDefault!(cardId);
    if (!CustomerIdentity.networkEnabled) {
      throw Exception('Card updates require a network connection.');
    }
    final res = await _client.post(
      '/checkout/cards/$cardId/default',
      headers: {
        'X-Customer-Id': CustomerIdentity.customerId,
        'X-HTTP-Method-Override': 'PATCH',
      },
      body: const <String, dynamic>{'_method': 'PATCH'},
    );
    if (res.statusCode != 200) {
      throw Exception(errorMessageFor(res));
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    return SavedCard.fromJson((j['card'] ?? j) as Map<String, dynamic>);
  }

  Future<void> deleteCard(String cardId) async {
    if (debugDelete != null) return debugDelete!(cardId);
    if (!CustomerIdentity.networkEnabled) return;
    final res = await _client.delete(
      '/checkout/cards/$cardId',
      headers: {'X-Customer-Id': CustomerIdentity.customerId},
    );
    if (res.statusCode != 200 && res.statusCode != 204) {
      throw Exception(errorMessageFor(res));
    }
  }

  static String errorMessageFor(dynamic res, {int? status, String? body}) {
    final statusCode = status ?? (res as dynamic).statusCode as int;
    final rawBody = body ?? (res as dynamic).body as String;
    String backendMessage = '';
    try {
      final j = jsonDecode(rawBody) as Map<String, dynamic>;
      backendMessage = (j['error'] as String?)?.trim() ?? '';
      final code = (j['code'] as String?)?.trim() ?? '';
      if (code.isNotEmpty && backendMessage.isNotEmpty) {
      backendMessage = '$backendMessage ($code)';
    }
    } catch (_) {}
    return switch (statusCode) {
      400 => backendMessage.isEmpty ? 'Invalid card details' : backendMessage,
      401 || 403 => 'Authentication failed. Please sign in again.',
      404 =>
        'Card saving is not available on the server yet - backend needs an update.',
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
    debugSetDefault = null;
    debugDelete = null;
  }
}
