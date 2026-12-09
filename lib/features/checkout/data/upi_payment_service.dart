import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:oxro/app/api/api_client.dart';
import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/features/checkout/data/upi_intent.dart';

class UpiPaymentCreateResult {
  const UpiPaymentCreateResult({
    required this.ok,
    this.txnid,
    this.intentUriData,
    this.amountPaise,
    this.error,
    this.code,
  });
  final bool ok;
  final String? txnid;
  final String? intentUriData;
  final int? amountPaise;
  final String? error;
  final String? code;
}

class UpiPaymentStatusResult {
  const UpiPaymentStatusResult({
    required this.status,
    this.orderId,
    this.error,
    this.amountPaise,
  });
  final String
  status; // success|pending|failed|cancelled|verification_required|error
  final String? orderId;
  final String? error;
  final int? amountPaise;
  bool get isSuccess => status == 'success';
  bool get isTerminalFailure => status == 'failed' || status == 'cancelled';
}

class UpiPaymentService {
  UpiPaymentService._();
  static final UpiPaymentService instance = UpiPaymentService._();

  final Map<String, Future<UpiPaymentStatusResult>> _inFlight = {};

  @visibleForTesting
  bool debugForceLaunchFail = false;
  @visibleForTesting
  String debugStatus = 'success';

  bool get isDebugSuccess => debugStatus == 'success';
  @visibleForTesting
  String? debugLastTxnid;
  @visibleForTesting
  String? debugLastLaunchUri;
  @visibleForTesting
  String? debugLastUpiApp;

  @visibleForTesting
  void resetForTests() {
    debugForceLaunchFail = false;
    debugStatus = 'success';
    debugLastTxnid = null;
    debugLastLaunchUri = null;
    debugLastUpiApp = null;
    _inFlight.clear();
  }

  Future<UpiPaymentCreateResult> create({
    required Map<String, Object?> quoteInputs,
    required String upiApp,
    String? orderId,
  }) async {
    if (!CustomerIdentity.networkEnabled) {
      debugLastTxnid = 'test_upi_txn';
      return const UpiPaymentCreateResult(
        ok: true,
        txnid: 'test_upi_txn',
        intentUriData: 'pa=test@payu&pn=OXRO&am=1.00&cu=INR',
        amountPaise: 100,
      );
    }
    final body = <String, Object?>{...quoteInputs, 'upiApp': upiApp};
    if (orderId != null) body['orderId'] = orderId;
    final res = await ApiClient().post(
      '/checkout/upi/create',
      body: body,
      timeout: const Duration(seconds: 30),
    );
    final data = _json(res.body);
    if (res.statusCode == 201) {
      return UpiPaymentCreateResult(
        ok: true,
        txnid: data['txnid']?.toString(),
        intentUriData: data['intentUriData']?.toString(),
        amountPaise: (data['amountPaise'] as num?)?.toInt(),
      );
    }
    return UpiPaymentCreateResult(
      ok: false,
      error: data['error']?.toString() ?? 'Could not start UPI payment',
      code: data['code']?.toString(),
    );
  }

  Future<bool> launch({
    required String intentUriData,
    required String upiApp,
  }) async {
    debugLastLaunchUri = intentUriData;
    debugLastUpiApp = upiApp;
    if (!CustomerIdentity.networkEnabled) {
      return !debugForceLaunchFail;
    }
    final uri = _buildIntentUri(intentUriData, upiApp);
    return launchUpiUri(uri, upiApp: upiApp);
  }

  Future<UpiPaymentStatusResult> status(String txnid) {
    final existing = _inFlight[txnid];
    if (existing != null) return existing;
    final fut = _statusInner(txnid).whenComplete(() => _inFlight.remove(txnid));
    _inFlight[txnid] = fut;
    return fut;
  }

  Future<UpiPaymentStatusResult> _statusInner(String txnid) async {
    if (!CustomerIdentity.networkEnabled) {
      return UpiPaymentStatusResult(
        status: debugStatus,
        orderId: debugStatus == 'success' ? 'OXRO_TEST_UPI' : null,
      );
    }
    final res = await ApiClient().get(
      '/checkout/upi/status/${Uri.encodeComponent(txnid)}',
      timeout: const Duration(seconds: 20),
    );
    final data = _json(res.body);
    if (res.statusCode != 200) {
      return UpiPaymentStatusResult(
        status: 'error',
        error: data['error']?.toString() ?? 'Could not verify payment',
      );
    }
    return UpiPaymentStatusResult(
      status: data['status']?.toString() ?? 'pending',
      orderId: data['orderId']?.toString(),
      error: data['error']?.toString(),
      amountPaise: (data['amountPaise'] as num?)?.toInt(),
    );
  }

  String _buildIntentUri(String intentUriData, String upiApp) {
    final raw = intentUriData.trim();
    if (raw.startsWith('upi://') ||
        raw.startsWith('intent://') ||
        raw.startsWith('tez://') ||
        raw.startsWith('phonepe://') ||
        raw.startsWith('paytmmp://') ||
        raw.startsWith('gpay://')) {
      return raw;
    }
    final data = raw.startsWith('?') ? raw.substring(1) : raw;
    // For specific apps use android intent package when possible; generic uses upi://pay.
    if (upiApp == 'any') return 'upi://pay?$data';
    final pkg = kUpiAppPackages[upiApp];
    if (pkg == null) return 'upi://pay?$data';
    return 'intent://pay?$data#Intent;scheme=upi;package=$pkg;end';
  }

  Map<String, dynamic> _json(String body) {
    try {
      final v = jsonDecode(body);
      if (v is Map<String, dynamic>) return v;
      if (v is Map) return Map<String, dynamic>.from(v);
    } catch (_) {}
    return const {};
  }
}
