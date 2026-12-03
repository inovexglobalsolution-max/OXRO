import 'dart:convert';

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
    if (res.statusCode != 201) {
      throw Exception(errorMessageFor(res));
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final cardJson = j['card'] as Map<String, dynamic>? ?? j;
    return SavedCard.fromJson(cardJson);
  }

  static String errorMessageFor(dynamic res) {
    final statusCode = (res as dynamic).statusCode;
    final body = (res as dynamic).body;
    String msg = 'Could not save card';
    try {
      final j = jsonDecode(body) as Map<String, dynamic>;
      msg = (j['error'] as String?) ?? msg;
    } catch (_) {}
    if (statusCode == 404) {
      return 'Card saving is unavailable — backend may not be updated yet.';
    }
    return msg;
  }

  @visibleForTesting
  static void resetForTests() {
    debugTokenize = null;
    debugSavedCards = null;
  }
}
