import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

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

  /// Opens Razorpay Standard Checkout so Razorpay securely collects card
  /// details and (when account has saved-cards enabled) tokenizes/saves the
  /// card for the customer. Raw card details never touch OXRO backend.
  Future<List<SavedCard>> addCardViaRazorpay({
    required BuildContext context,
  }) async {
    if (!CustomerIdentity.networkEnabled) {
      throw Exception('Card saving requires network/payment configuration.');
    }
    final prefill = _prefill();
    final customer = await _postJson(
      '/checkout/razorpay-customer',
      body: {
        'name': prefill['name'],
        'email': prefill['email'],
        'contact': prefill['contact'],
      },
    );
    final customerId = customer['razorpayCustomerId']?.toString();
    final keyId = customer['keyId']?.toString() ?? '';

    const cardVerificationPaise = 100;
    final order = await _postJson(
      '/checkout/cards/registration-order',
      body: {
        'amountPaise': cardVerificationPaise,
        'receipt': 'cardreg_${DateTime.now().millisecondsSinceEpoch}',
        'razorpayCustomerId': customerId,
        'name': prefill['name'],
        'email': prefill['email'],
        'contact': prefill['contact'],
      },
    );
    final orderId = order['razorpayOrderId']?.toString();
    final orderKey = (order['keyId']?.toString().isNotEmpty == true)
        ? order['keyId'].toString()
        : keyId;
    final amount = (order['amount'] as num?)?.toInt() ?? cardVerificationPaise;
    if (orderId == null || orderId.isEmpty || orderKey.isEmpty) {
      throw Exception('Could not start secure card save.');
    }

    final completer = Completer<Map<String, dynamic>?>();
    final rz = Razorpay();
    rz.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
      if (!completer.isCompleted) {
        completer.complete({
          'razorpayPaymentId': r.paymentId,
          'razorpayOrderId': r.orderId,
          'razorpaySignature': r.signature,
        });
      }
    });
    rz.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      debugPrint('RazorpayCardService error: ${r.code} ${r.message}');
      if (!completer.isCompleted) completer.complete(null);
    });
    rz.on(Razorpay.EVENT_EXTERNAL_WALLET, (_) {
      if (!completer.isCompleted) completer.complete(null);
    });

    final options = PaymentGateway.buildRazorpayOptions(
      keyId: orderKey,
      amountPaise: amount,
      razorpayOrderId: orderId,
      method: PaymentMethod.card,
      name: prefill['name'],
      email: prefill['email'],
      contact: prefill['contact'],
      customerId: customerId,
      rememberCustomer: true,
    );
    options['description'] = 'Card verification (save card only)';
    options['modal'] = {'confirm_close': true};
    rz.open(options);

    final result = await completer.future.timeout(
      const Duration(minutes: 5),
      onTimeout: () => null,
    );
    rz.clear();
    if (result == null) {
      throw Exception('Card save cancelled or failed.');
    }

    final verify = await _postJson(
      '/checkout/cards/verify-registration',
      body: {
        ...result,
        'razorpayCustomerId': customerId ?? order['razorpayCustomerId'],
        'name': prefill['name'],
        'email': prefill['email'],
        'contact': prefill['contact'],
      },
    );
    final cards = (verify['cards'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => SavedCard.fromJson(e.cast<String, dynamic>()))
        .toList();
    PaymentStore.instance.setSavedCards(cards);
    if (cards.isEmpty) {
      // Verification succeeded but token list not available (feature not enabled).
      // Keep it explicit instead of fabricating a card.
      final warning = verify['warning']?.toString();
      throw Exception(
        warning?.isNotEmpty == true
            ? warning!
            : 'Card payment verified, but saved-card token was not returned by Razorpay. Enable Saved Cards/TokenHQ on the Razorpay account.',
      );
    }
    return cards;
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
