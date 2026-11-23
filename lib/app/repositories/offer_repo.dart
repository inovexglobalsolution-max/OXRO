import 'dart:convert';

import 'package:oxro/app/api/api_client.dart';
import 'package:oxro/app/api/customer_identity.dart';

/// Customer-side restaurant offers API.
class OfferRepo {
  final ApiClient _client = ApiClient();

  static String get _cid =>
      'customerId=${Uri.encodeComponent(CustomerIdentity.customerId)}';

  Future<List<dynamic>?> list() async {
    final res = await _client.get('/offers?$_cid');
    if (res.statusCode != 200) return null;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) return null;
    return decoded['offers'] is List ? decoded['offers'] as List : const [];
  }

  Future<bool> markSeen({List<String>? offerIds}) async {
    final res = await _client.post(
      '/offers/seen',
      body: {'customerId': CustomerIdentity.customerId, 'offerIds': ?offerIds},
    );
    return res.statusCode == 200;
  }
}
