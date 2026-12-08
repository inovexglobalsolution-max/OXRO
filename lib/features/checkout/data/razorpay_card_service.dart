import 'dart:convert';

import 'package:flutter/widgets.dart';

import 'package:oxro/app/api/api_client.dart';
import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/features/checkout/data/payment_gateway.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';
import 'package:oxro/features/checkout/data/saved_card.dart';

class RazorpayCardService {
  RazorpayCardService._();
  static final RazorpayCardService instance = RazorpayCardService._();

  final ApiClient _api = ApiClient();

  @visibleForTesting
  Future<Map<String, dynamic>> Function(String path, {Object? body})?
  debugPostJson;
  @visibleForTesting
  Future<Map<String, dynamic>> Function(String path)? debugGetJson;

  void resetForTests() {
    debugPostJson = null;
    debugGetJson = null;
  }

  Future<Map<String, dynamic>> _postJson(String path, {Object? body}) async {
    if (debugPostJson != null) return debugPostJson!(path, body: body);
    final res = await _api.post(
      path,
      body: body,
      timeout: const Duration(seconds: 30),
    );
    final decoded = jsonDecode(res.body.isEmpty ? '{}' : res.body);
    final map = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (map['error'] ?? 'Request failed (${res.statusCode})').toString(),
      );
    }
    return map;
  }

  Map<String, String?> _prefill() => PaymentGateway.resolvePrefill();

  Future<String?> ensureCustomerId() async {
    if (!CustomerIdentity.networkEnabled) return null;
    final prefill = _prefill();
    final data = await _postJson(
      '/checkout/razorpay-customer',
      body: {
        'name': prefill['name'],
        'email': prefill['email'],
        'contact': prefill['contact'],
      },
    );
    final id = data['razorpayCustomerId']?.toString();
    return (id == null || id.isEmpty) ? null : id;
  }

  Future<List<SavedCard>> _listCards() async {
    try {
      final res = await _api.get(
        '/checkout/cards',
        headers: {'X-Customer-Id': CustomerIdentity.customerId},
        timeout: const Duration(seconds: 20),
      );
      if (res.statusCode != 200) return const <SavedCard>[];
      final body = jsonDecode(res.body.isEmpty ? '{}' : res.body);
      final list = body is Map<String, dynamic>
          ? (body['cards'] as List? ?? const [])
          : const [];
      return list
          .whereType<Map>()
          .map((e) => SavedCard.fromJson(e.cast<String, dynamic>()))
          .toList();
    } catch (_) {
      return const <SavedCard>[];
    }
  }

  Future<List<SavedCard>> syncCards() async {
    if (!CustomerIdentity.networkEnabled) {
      return _listCards();
    }
    try {
      final prefill = _prefill();
      final data = await _postJson(
        '/checkout/cards/sync',
        body: {
          'name': prefill['name'],
          'email': prefill['email'],
          'contact': prefill['contact'],
        },
      );
      final cards = (data['cards'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => SavedCard.fromJson(e.cast<String, dynamic>()))
          .toList();
      PaymentStore.instance.setSavedCards(cards);
      return cards;
    } catch (_) {
      // Fall back to plain list endpoint.
      final cards = await _listCards();
      PaymentStore.instance.setSavedCards(cards);
      return cards;
    }
  }

  Future<SavedCard> setDefault(String cardId) async {
    final res = await _api.post(
      '/checkout/cards/$cardId/default',
      headers: {
        'X-Customer-Id': CustomerIdentity.customerId,
        'X-HTTP-Method-Override': 'PATCH',
      },
      body: const <String, dynamic>{'_method': 'PATCH'},
      timeout: const Duration(seconds: 20),
    );
    if (res.statusCode != 200) {
      throw Exception(
        (jsonDecode(res.body.isEmpty ? '{}' : res.body)
                    as Map<String, dynamic>)['error']
                ?.toString() ??
            'Could not set default card.',
      );
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    return SavedCard.fromJson((j['card'] ?? j) as Map<String, dynamic>);
  }

  Future<void> deleteCard(String cardId) async {
    final res = await _api.delete(
      '/checkout/cards/$cardId',
      headers: {'X-Customer-Id': CustomerIdentity.customerId},
      timeout: const Duration(seconds: 20),
    );
    if (res.statusCode != 200 && res.statusCode != 204) {
      throw Exception(
        (jsonDecode(res.body.isEmpty ? '{}' : res.body)
                    as Map<String, dynamic>)['error']
                ?.toString() ??
            'Could not delete card.',
      );
    }
  }
}
