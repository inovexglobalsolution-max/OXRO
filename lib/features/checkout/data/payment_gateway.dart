import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import 'package:oxro/app/api/api_client.dart';
import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/features/checkout/data/gateway_config.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';
import 'package:oxro/features/checkout/data/upi_intent.dart';

/// Result of [PaymentGateway.charge].
///
/// [upiIntentLaunched] is true when the bill was handed to the UPI app
/// directly (unverified, fire-and-forget). Callers then hold the order
/// behind an "I've paid" confirmation instead of treating it as paid.
class ChargeResult {
  const ChargeResult({
    required this.success,
    this.upiIntentLaunched = false,
    this.upiApp,
    this.razorpayOrderId,
    this.razorpayPaymentId,
    this.razorpaySignature,
  });

  final bool success;
  final bool upiIntentLaunched;
  final String? upiApp;
  final String? razorpayOrderId;
  final String? razorpayPaymentId;
  final String? razorpaySignature;

  static const failed = ChargeResult(success: false);
  static const cod = ChargeResult(success: true);
  static const paid = ChargeResult(success: true);
}

/// Payment gateway. Real Razorpay checkout for UPI/Card; direct UPI intent
/// for UPI apps; COD handled by the caller.
class PaymentGateway {
  PaymentGateway._();

  static final PaymentGateway instance = PaymentGateway._();

  bool _failNext = false;

  @visibleForTesting
  void failNextForTests() => _failNext = true;

  @visibleForTesting
  void resetForTests() {
    _failNext = false;
    debugForceUpiIntent = false;
    debugLaunchFails = false;
    debugLastUpiUri = null;
  }

  /// Test hook: when true (and [CustomerIdentity.networkEnabled] is false,
  /// i.e. under `FLUTTER_TEST`), the mock path records the intent URI in
  /// [debugLastUpiUri] and reports the intent as launched.
  @visibleForTesting
  bool debugForceUpiIntent = false;

  /// Test hook: force the launch to fail so the caller falls back to Razorpay.
  @visibleForTesting
  bool debugLaunchFails = false;

  /// Test hook: last `upi://pay` URI built by the direct-intent path.
  @visibleForTesting
  String? debugLastUpiUri;

  Future<ChargeResult> charge(
    PaymentMethod method,
    int amountPaise, {
    BuildContext? context,
  }) async {
    if (method == PaymentMethod.cod) return ChargeResult.cod;

    final store = PaymentStore.instance;
    final upiApp = method == PaymentMethod.upi ? store.upiApp : null;

    // Test / offline / no-UI path: keep the legacy mock so widget tests stay
    // deterministic, but still model the direct-intent branch when a test
    // opts in via [debugForceUpiIntent].
    if (context == null || !CustomerIdentity.networkEnabled) {
      if (debugForceUpiIntent && upiApp != null) {
        debugLastUpiUri = _buildIntentUri(amountPaise, upiApp: upiApp);
        if (debugLaunchFails) {
          // Launch failed → caller falls back to the Razorpay mock (success).
          return ChargeResult.paid;
        }
        return ChargeResult(
          success: true,
          upiIntentLaunched: true,
          upiApp: upiApp,
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 1000));
      if (_failNext) {
        _failNext = false;
        return ChargeResult.failed;
      }
      return ChargeResult.paid;
    }

    // Direct UPI intent: hand the bill straight to the chosen UPI app.
    // A picked UPI app always opens that app directly — Razorpay is only
    // the fallback when the launch itself fails (no app / blocked intent).
    if (upiApp != null && Platform.isAndroid) {
      final config = await GatewayConfigStore.instance.load();
      final uri = Uri.parse(
        _buildIntentUri(amountPaise, config: config, upiApp: upiApp),
      );
      debugLastUpiUri = uri.toString();
      final launched = await launchUpiIntent(uri, upiApp: upiApp);
      if (launched) {
        return ChargeResult(
          success: true,
          upiIntentLaunched: true,
          upiApp: upiApp,
        );
      }
      // Launch failed — fall through to the Razorpay checkout.
    }

    final client = ApiClient();
    debugPrint('PaymentGateway: baseUrl=${client.baseUrl}');
    try {
      // 1. Create Razorpay order server-side (key_secret never leaves backend).
      final createRes = await client.post(
        '/checkout/razorpay-order',
        body: {
          'amountPaise': amountPaise,
          'receipt': 'oxro_${DateTime.now().millisecondsSinceEpoch}',
        },
        timeout: const Duration(seconds: 30),
      );
      if (createRes.statusCode != 201) {
        debugPrint(
          'PaymentGateway: create order HTTP ${createRes.statusCode} ${createRes.body}',
        );
        return ChargeResult.failed;
      }
      final created = jsonDecode(createRes.body) as Map<String, dynamic>;
      final keyId = created['keyId'] as String?;
      final razorpayOrderId = created['razorpayOrderId'] as String?;
      if (keyId == null || razorpayOrderId == null) {
        return ChargeResult.failed;
      }

      // 2. Open Razorpay checkout (GPay/UPI/Cards).
      final completer = Completer<Map<String, dynamic>?>();
      final razorpay = Razorpay();
      razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
        if (!completer.isCompleted) {
          completer.complete({
            'paymentId': r.paymentId,
            'orderId': r.orderId,
            'signature': r.signature,
          });
        }
      });
      razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
        if (!completer.isCompleted) completer.complete(null);
      });
      razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (_) {
        if (!completer.isCompleted) completer.complete(null);
      });

      final methodOptions = switch (method) {
        PaymentMethod.card => {'card': true},
        PaymentMethod.upi => {'upi': true},
        PaymentMethod.wallet => {'wallet': true},
        _ => {'upi': true, 'card': true, 'netbanking': true, 'wallet': true},
      };
      razorpay.open({
        'key': keyId,
        'amount': amountPaise,
        'currency': 'INR',
        'name': 'OXRO',
        'description': 'Food order payment',
        'order_id': razorpayOrderId,
        'method': methodOptions,
      });

      final result = await completer.future.timeout(
        const Duration(seconds: 120),
        onTimeout: () => null,
      );
      razorpay.clear();

      if (result == null) return ChargeResult.failed;

      // 3. Verify signature server-side.
      final verifyRes = await client.post(
        '/checkout/verify',
        body: {
          'razorpayOrderId': result['orderId'],
          'razorpayPaymentId': result['paymentId'],
          'razorpaySignature': result['signature'],
        },
        timeout: const Duration(seconds: 30),
      );
      if (verifyRes.statusCode == 200) {
        return ChargeResult(
          success: true,
          razorpayOrderId: result['orderId']?.toString(),
          razorpayPaymentId: result['paymentId']?.toString(),
          razorpaySignature: result['signature']?.toString(),
        );
      }
      return ChargeResult.failed;
    } catch (e, st) {
      debugPrint('PaymentGateway.charge: $e\n$st');
      return ChargeResult.failed;
    }
  }

  String _buildIntentUri(
    int amountPaise, {
    GatewayConfig? config,
    String? upiApp,
  }) {
    final configured = (config?.merchantVpa ?? '').trim();
    final vpa = configured.isEmpty ? 'oxro@okaxis' : configured;
    final paise = amountPaise < 0 ? 0 : amountPaise;
    final ts = DateTime.now().millisecondsSinceEpoch;
    final uri = buildUpiPayUri(
      merchantVpa: vpa,
      merchantName: config?.merchantName ?? 'OXRO',
      amountPaise: paise,
      transactionRef: 'oxro_$ts',
      transactionNote: 'OXRO order payment',
    );
    return uri.toString();
  }
}
