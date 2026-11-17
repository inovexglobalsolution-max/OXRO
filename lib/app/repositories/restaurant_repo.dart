import 'dart:convert';

import '../api/api_client.dart';
import '../api/customer_identity.dart';
import '../../features/restaurants/data/restaurant_repo.dart'
    as local_catalog;

/// One store row from `GET /restaurants`.
class DiscoverStore {
  const DiscoverStore({
    required this.id,
    required this.name,
    required this.cuisines,
    required this.rating,
    required this.reviewCount,
    required this.distanceLabel,
    required this.etaMinutes,
  });

  final String id;
  final String name;
  final List<String> cuisines;
  final double rating;
  final int reviewCount;
  final String distanceLabel;
  final int etaMinutes;

  factory DiscoverStore.fromJson(Map<String, dynamic> json) {
    final cuisines = (json['cuisines'] as List?)?.cast<String>() ??
        const <String>[];
    return DiscoverStore(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      cuisines: cuisines,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['reviews'] as num?)?.toInt() ?? 0,
      distanceLabel: json['distanceLabel'] as String? ?? '',
      etaMinutes: (json['etaMinutes'] as num?)?.toInt() ?? 0,
    );
  }
}

class RestaurantRepo {
  final ApiClient _client = ApiClient();

  /// Backend-driven store list for the Discover Stores rail. Throws when
  /// the backend cannot be reached — the UI shows an error + retry.
  /// Under `flutter test` (CustomerIdentity.networkEnabled == false) the
  /// deterministic local catalogue is returned instead.
  Future<List<DiscoverStore>> fetchRestaurants() async {
    if (!CustomerIdentity.networkEnabled) {
      return local_catalog.RestaurantRepo.all
          .map(
            (r) => DiscoverStore(
              id: r.id,
              name: r.name,
              cuisines: r.cuisines,
              rating: r.rating,
              reviewCount: r.ratingCount,
              distanceLabel: r.distanceLabel,
              etaMinutes: r.etaMinutes,
            ),
          )
          .toList(growable: false);
    }
    final res = await _client.get('/restaurants');
    if (res.statusCode != 200) {
      throw RestaurantRepoException('Failed to load stores', res.statusCode);
    }
    try {
      final decoded = (jsonDecode(res.body) as Map)['restaurants'] as List?;
      return (decoded ?? const [])
          .whereType<Map>()
          .map((e) => DiscoverStore.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    } catch (_) {
      throw RestaurantRepoException('Malformed store response', res.statusCode);
    }
  }

  Future<List<dynamic>> fetchMenu(String restaurantId) async {
    final response = await _client.get('/restaurants/$restaurantId/menu');
    if (response.statusCode != 200) return const [];
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final menu = decoded['menu'];
    return menu is List ? menu : const [];
  }
}

class RestaurantRepoException implements Exception {
  RestaurantRepoException(this.message, this.statusCode);

  final String message;
  final int statusCode;

  @override
  String toString() => message;
}
