import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import 'package:oxro/app/api/api_client.dart';
import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/features/account/data/profile_store.dart';
import 'package:oxro/features/address/data/address_store.dart';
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
  Razorpay? _activeRazorpay;

  @visibleForTesting
  void failNextForTests() => _failNext = true;

  @visibleForTesting
  void resetForTests() {
    _failNext = false;
    debugForceUpiIntent = false;
    debugLaunchFails = false;
    debugLastUpiUri = null;
    debugForceOpenThrow = false;
    debugSkipRealOpen = false;
    debugOpenCalled = false;
    debugLastOpenOptions = null;
    razorpayTimeout = const Duration(seconds: 20);
  }

  /// Builds Razorpay checkout options. Prefill keeps the checkout from asking
  /// for contact details again (screenshot flow).
  static Map<String, dynamic> buildRazorpayOptions({
    required String keyId,
    required int amountPaise,
    required String razorpayOrderId,
    required PaymentMethod method,
    String? name,
    String? email,
    String? contact,
    String? customerId,
    bool rememberCustomer = false,
    String description = 'Food order payment',
    String? upiApp,
  }) {
    final methodOptions = switch (method) {
      PaymentMethod.card => {
        'card': true,
        'upi': false,
        'netbanking': false,
        'wallet': false,
        'emi': false,
        'paylater': false,
      },
      PaymentMethod.upi => {'upi': true},
      PaymentMethod.wallet => {'wallet': true},
      _ => {'upi': true, 'card': true, 'netbanking': true, 'wallet': true},
    };
    final options = <String, dynamic>{
      'key': keyId,
      'amount': amountPaise,
      'currency': 'INR',
      'name': 'OXRO',
      'description': description,
      'order_id': razorpayOrderId,
      'method': methodOptions,
      'retry': {'enabled': false},
    };
    if (customerId != null && customerId.trim().isNotEmpty) {
      options['customer_id'] = customerId.trim();
      options['remember_customer'] = rememberCustomer;
      // Saved-card reuse can require CVV/OTP; don't auto-close checkout.
      options['timeout'] = 300;
    }
    final prefill = <String, dynamic>{
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (contact != null && contact.trim().isNotEmpty)
        'contact': contact.trim(),
    };
    // For Razorpay UPI intent flow, hint the chosen app.
    if (method == PaymentMethod.upi && upiApp != null && upiApp.isNotEmpty) {
      final app = switch (upiApp) {
        'gpay' => 'google_pay',
        'phonepe' => 'phonepe',
        'paytm' => 'paytm',
        'whatsapp' => 'whatsapp',
        _ => null,
      };
      final package = switch (upiApp) {
        'gpay' => 'com.google.android.apps.nbu.paisa.user',
        'phonepe' => 'com.phonepe.app',
        'paytm' => 'net.one97.paytm',
        'whatsapp' => 'com.whatsapp',
        _ => null,
      };
      if (app != null) {
        prefill['method'] = 'upi';
        options['config'] = {
          'display': {
            'blocks': {
              'banks': {
                'name': 'Pay via UPI',
                'instruments': [
                  {
                    'method': 'upi',
                    'flows': ['intent'],
                    'apps': [app],
                  },
                ],
              },
            },
            'sequence': ['block.banks'],
            'preferences': {'show_default_blocks': false},
          },
        };
        options['_flow'] = 'intent';
        options['_[flow]'] = 'intent';
        if (package != null) {
          options['preferred_apps_order'] = [package];
          options['other_apps_order'] = <String>[];
        }
      }
    }
    if (prefill.isNotEmpty) options['prefill'] = prefill;
    return options;
  }

  static String? _sanitizePhone(String? raw) {
    if (raw == null) return null;
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return digits;
    if (digits.length == 12 && digits.startsWith('91')) {
      return digits.substring(2);
    }
    if (digits.length > 10) return digits.substring(digits.length - 10);
    return null;
  }

  static Map<String, String?> resolvePrefill() {
    final profile = ProfileStore.instance;
    final address = AddressStore.instance.address;
    final name = profile.name?.trim().isNotEmpty == true
        ? profile.name!.trim()
        : (address?.name.trim().isNotEmpty == true
              ? address!.name.trim()
              : null);
    final email = profile.email?.trim();
    final contact =
        _sanitizePhone(profile.phone) ?? _sanitizePhone(address?.phone);
    return {'name': name, 'email': email, 'contact': contact};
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

  /// Test hook: throw from Razorpay.open to simulate plugin/open failure.
  @visibleForTesting
  bool debugForceOpenThrow = false;

  /// Test hook: skip the real Razorpay.open call (used by unit tests).
  @visibleForTesting
  bool debugSkipRealOpen = false;

  @visibleForTesting
  bool debugOpenCalled = false;

  @visibleForTesting
  Map<String, dynamic>? debugLastOpenOptions;

  @visibleForTesting
  Duration razorpayTimeout = const Duration(seconds: 20);

  Future<ChargeResult> charge(
    PaymentMethod method,
    int amountPaise, {
    BuildContext? context,
    String? oxroOrderId,
    Map<String, Object?>? quoteInputs,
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
          // Launch failed -> caller falls back to the Razorpay mock (success).
          return const ChargeResult(
            success: true,
            razorpayOrderId: 'mock_order',
            razorpayPaymentId: 'mock_pay',
            razorpaySignature: 'mock_sig',
          );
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
      return const ChargeResult(
        success: true,
        razorpayOrderId: 'mock_order',
        razorpayPaymentId: 'mock_pay',
        razorpaySignature: 'mock_sig',
      );
    }

    // Direct UPI intent: hand the bill straight to the chosen UPI app.
    // A picked UPI app always opens that app directly - Razorpay is only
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
      // Launch failed - fall through to the Razorpay checkout.
    }

    final client = ApiClient();
    debugPrint('PaymentGateway: baseUrl=${client.baseUrl}');
    try {
      // 1. Create Razorpay order server-side (key_secret never leaves backend).
      final createBody = <String, Object?>{
        'amountPaise': amountPaise,
        'receipt': 'oxro_${DateTime.now().millisecondsSinceEpoch}',
        'orderId': oxroOrderId,
        ...?quoteInputs,
      };
      final createRes = await client.post(
        '/checkout/razorpay-order',
        body: createBody,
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
      final serverAmount = (created['amount'] as num?)?.toInt();
      if (keyId == null ||
          razorpayOrderId == null ||
          serverAmount != amountPaise) {
        debugPrint(
          'PaymentGateway: create order mismatch serverAmount=$serverAmount expected=$amountPaise',
        );
        return ChargeResult.failed;
      }

      // 2. Open Razorpay checkout (GPay/UPI/Cards).
      final completer = Completer<Map<String, dynamic>?>();
      _activeRazorpay?.clear();
      final razorpay = Razorpay();
      _activeRazorpay = razorpay;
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
        debugPrint('PaymentGateway: razorpay error ${r.code} ${r.message}');
        if (!completer.isCompleted) completer.complete(null);
      });
      razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (_) {
        debugPrint('PaymentGateway: razorpay external wallet event');
        if (!completer.isCompleted) completer.complete(null);
      });

      final prefill = resolvePrefill();
      String? razorpayCustomerId;
      if (method == PaymentMethod.card && CustomerIdentity.networkEnabled) {
        try {
          final custRes = await client.post(
            '/checkout/razorpay-customer',
            body: {
              'name': prefill['name'],
              'email': prefill['email'],
              'contact': prefill['contact'],
            },
            timeout: const Duration(seconds: 15),
          );
          if (custRes.statusCode == 200) {
            final m = jsonDecode(custRes.body) as Map<String, dynamic>;
            final id = m['razorpayCustomerId']?.toString();
            if (id != null && id.isNotEmpty) razorpayCustomerId = id;
          }
        } catch (_) {
          // Continue without customer_id; checkout can still take card payment.
        }
      }
      final options = buildRazorpayOptions(
        keyId: keyId,
        amountPaise: amountPaise,
        razorpayOrderId: razorpayOrderId,
        method: method,
        name: prefill['name'],
        email: prefill['email'],
        contact: prefill['contact'],
        customerId: razorpayCustomerId,
        rememberCustomer:
            method == PaymentMethod.card && razorpayCustomerId != null,
      );
      debugOpenCalled = true;
      debugLastOpenOptions = Map<String, dynamic>.from(options);
      debugPrint(
        'PaymentGateway: opening razorpay order=$razorpayOrderId method=$method',
      );
      if (debugForceOpenThrow) {
        throw StateError('debug razorpay open failed');
      }
      if (!debugSkipRealOpen) {
        razorpay.open(options);
      }

      final result = await completer.future.timeout(
        razorpayTimeout,
        onTimeout: () {
          debugPrint('PaymentGateway: razorpay open/response timeout');
          return null;
        },
      );
      razorpay.clear();
      if (identical(_activeRazorpay, razorpay)) _activeRazorpay = null;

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
      _activeRazorpay?.clear();
      _activeRazorpay = null;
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
