import 'dart:convert';
import 'dart:typed_data';

import 'package:oxro/app/api/api_client.dart';
import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/features/orders/data/order_rating.dart';

/// Server-backed order ratings (partner + restaurant per delivered order).
class OrderRatingRepo {
  final ApiClient _client = ApiClient();

  static String get _cid =>
      'customerId=${Uri.encodeComponent(CustomerIdentity.customerId)}';

  Future<List<dynamic>?> list() async {
    final res = await _client.get('/order-ratings?$_cid');
    if (res.statusCode != 200) return null;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) return null;
    return decoded['ratings'] is List ? decoded['ratings'] as List : const [];
  }

  /// Upserts the whole merged record for one order.
  Future<bool> upsert(OrderRating rating) async {
    final res = await _client.post(
      '/order-ratings',
      body: <String, dynamic>{
        'customerId': CustomerIdentity.customerId,
        ...rating.toJson(),
      },
    );
    return res.statusCode == 201;
  }

  /// Uploads one dish photo (base64, like the delivery-audio upload).
  /// Returns the storage path, or null when the upload fails.
  Future<String?> uploadPhoto({
    required String orderId,
    required int index,
    required Uint8List bytes,
  }) async {
    final res = await _client.post(
      '/order-ratings/photos',
      body: <String, dynamic>{
        'customerId': CustomerIdentity.customerId,
        'orderId': orderId,
        'index': index,
        'base64': base64Encode(bytes),
        'mime': 'image/jpeg',
      },
    );
    if (res.statusCode != 200 && res.statusCode != 201) return null;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) return null;
    return decoded['path'] as String?;
  }
}
