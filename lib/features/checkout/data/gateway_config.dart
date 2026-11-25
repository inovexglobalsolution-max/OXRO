import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:oxro/app/api/api_client.dart';
import 'package:oxro/app/api/customer_identity.dart';

/// Merchant config served by the backend (`GET /checkout/gateway`).
///
/// The merchant VPA is public by nature (it appears on UPI collect
/// screens) — shipping it from the backend keeps it configurable without
/// releasing an app update. When the backend is unreachable or the VPA is
/// missing, callers fall back to the Razorpay checkout instead of
/// failing the payment.
class GatewayConfig {
  const GatewayConfig({required this.merchantVpa, required this.merchantName});

  final String merchantVpa;
  final String merchantName;

  bool get upiIntentAvailable => merchantVpa.isNotEmpty;
}

class GatewayConfigStore {
  GatewayConfigStore._();

  static final GatewayConfigStore instance = GatewayConfigStore._();

  GatewayConfig? _cached;
  Future<GatewayConfig>? _inflight;

  @visibleForTesting
  void resetForTests() {
    _cached = null;
    _inflight = null;
  }

  /// Seeds the cache directly (widget tests / offline mocks).
  @visibleForTesting
  void setForTests(String merchantVpa) {
    _cached = GatewayConfig(merchantVpa: merchantVpa, merchantName: 'OXRO');
  }

  Future<GatewayConfig> load() async {
    final cached = _cached;
    if (cached != null) return cached;
    final inflight = _inflight;
    if (inflight != null) return inflight;
    final future = _fetch();
    _inflight = future;
    try {
      return await future;
    } finally {
      _inflight = null;
    }
  }

  Future<GatewayConfig> _fetch() async {
    if (!CustomerIdentity.networkEnabled) {
      _cached = const GatewayConfig(
        merchantVpa: '6383737008@hdfc',
        merchantName: 'OXRO',
      );
      return _cached!;
    }
    try {
      final res = await ApiClient().get(
        '/checkout/gateway',
        timeout: const Duration(seconds: 5),
      );
      if (res.statusCode != 200) {
        _cached = const GatewayConfig(
          merchantVpa: '6383737008@hdfc',
          merchantName: 'OXRO',
        );
        return _cached!;
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final served = (body['merchantVpa'] as String?)?.trim() ?? '';
      _cached = GatewayConfig(
        merchantVpa: served.isEmpty ? '6383737008@hdfc' : served,
        merchantName: (body['merchantName'] as String?) ?? 'OXRO',
      );
      return _cached!;
    } catch (_) {
      _cached = const GatewayConfig(
        merchantVpa: '6383737008@hdfc',
        merchantName: 'OXRO',
      );
      return _cached!;
    }
  }
}
