import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// One geocoder search/reverse result.
class PhotonSuggestion {
  const PhotonSuggestion({
    required this.latitude,
    required this.longitude,
    required this.displayName,
    this.line,
    this.city,
    this.state,
    this.pin,
  });

  final double latitude;
  final double longitude;
  final String displayName;
  final String? line;
  final String? city;
  final String? state;
  final String? pin;

  factory PhotonSuggestion.fromFeature(Map<String, dynamic> feature) {
    final geo = feature['geometry'] as Map<String, dynamic>?;
    final coords = (geo?['coordinates'] as List?) ?? const [];
    final lng = coords.isNotEmpty ? coords[0] as num? : null;
    final lat = coords.length > 1 ? coords[1] as num? : null;
    final p = (feature['properties'] as Map<String, dynamic>?) ?? const {};

    String pick(List<String> keys) {
      for (final k in keys) {
        final v = (p[k] as String?)?.trim() ?? '';
        if (v.isNotEmpty) return v;
      }
      return '';
    }

    final name = pick(const ['name']);
    final street = pick(const ['street', 'road', 'residential', 'pedestrian']);
    final houseNumber = pick(const ['housenumber', 'house_number']);
    final locality = pick(const [
      'locality',
      'district',
      'suburb',
      'neighbourhood',
      'quarter',
      'city_district',
      'county',
      'village',
      'town',
    ]);
    final city = pick(const [
      'city',
      'town',
      'village',
      'municipality',
      'county',
    ]);
    final state = pick(const ['state', 'state_district', 'region']);
    final postcode = pick(const ['postcode', 'postalcode']);

    final house = [houseNumber, street].where((s) => s.isNotEmpty).join(' ');
    final area = locality.isNotEmpty && locality != city ? locality : '';
    final line = house.isNotEmpty
        ? (area.isNotEmpty ? '$house, $area' : house)
        : (area.isNotEmpty ? area : (name.isNotEmpty ? name : null));

    final displayParts = <String>[
      if (name.isNotEmpty) name,
      if (house.isNotEmpty && house != name) house,
      if (area.isNotEmpty && area != name && area != house) area,
      if (city.isNotEmpty && city != area) city,
      if (state.isNotEmpty) state,
      if (postcode.isNotEmpty) postcode,
    ];
    final seen = <String>{};
    final unique = <String>[];
    for (final part in displayParts) {
      final key = part.toLowerCase();
      if (seen.add(key)) unique.add(part);
    }
    return PhotonSuggestion(
      latitude: lat?.toDouble() ?? 0,
      longitude: lng?.toDouble() ?? 0,
      displayName: unique.join(', '),
      line: line,
      city: city.isNotEmpty ? city : (locality.isNotEmpty ? locality : null),
      state: state.isNotEmpty ? state : null,
      pin: postcode.isNotEmpty ? postcode : null,
    );
  }

  bool get hasReadableAddress =>
      (displayName.trim().isNotEmpty) ||
      (line?.trim().isNotEmpty ?? false) ||
      (city?.trim().isNotEmpty ?? false);
}

/// Photon (OpenStreetMap) geocoder with Nominatim reverse fallback.
class PhotonClient {
  PhotonClient({
    http.Client? client,
    this.baseUrl = 'https://photon.komoot.io',
    this.nominatimBaseUrl = 'https://nominatim.openstreetmap.org',
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final String nominatimBaseUrl;
  final Map<String, _CacheEntry> _reverseCache = {};

  static PhotonClient? _singleton;

  static PhotonClient get shared => _singleton ??= PhotonClient();

  @visibleForTesting
  static void injectForTests(PhotonClient client) {
    _singleton?._client.close();
    _singleton = client;
  }

  @visibleForTesting
  static PhotonClient newForTests(http.Client client) =>
      PhotonClient(client: client);

  void dispose() => _client.close();

  Future<List<PhotonSuggestion>> search(String query, {int limit = 6}) async {
    final q = query.trim();
    if (q.length < 3) return const [];
    try {
      final uri = Uri.parse('$baseUrl/api/').replace(
        queryParameters: {
          'q': q,
          'limit': '$limit',
          'lang': 'en',
          'bbox': '67.5,6.5,97.5,37.5',
        },
      );
      final res = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return const [];
      return parseSearchBody(res.body);
    } catch (_) {
      return const [];
    }
  }

  /// Coordinates -> readable address. Photon first, then Nominatim fallback.
  Future<PhotonSuggestion?> reverse(double latitude, double longitude) async {
    final key = _cacheKey(latitude, longitude);
    final cached = _reverseCache[key];
    if (cached != null && !cached.isExpired) return cached.value;

    final photon = await _reversePhoton(latitude, longitude);
    if (photon != null && photon.hasReadableAddress) {
      _reverseCache[key] = _CacheEntry(photon);
      return photon;
    }

    final nominatim = await _reverseNominatim(latitude, longitude);
    final best = nominatim ?? photon;
    if (best != null) _reverseCache[key] = _CacheEntry(best);
    return best;
  }

  Future<PhotonSuggestion?> _reversePhoton(double lat, double lng) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/reverse',
      ).replace(queryParameters: {'lat': '$lat', 'lon': '$lng', 'lang': 'en'});
      final res = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final parsed = parseReverseBody(res.body);
      if (parsed == null) return null;
      if (parsed.latitude == 0 && parsed.longitude == 0) {
        return PhotonSuggestion(
          latitude: lat,
          longitude: lng,
          displayName: parsed.displayName,
          line: parsed.line,
          city: parsed.city,
          state: parsed.state,
          pin: parsed.pin,
        );
      }
      return parsed;
    } catch (_) {
      return null;
    }
  }

  Future<PhotonSuggestion?> _reverseNominatim(double lat, double lng) async {
    try {
      final uri = Uri.parse('$nominatimBaseUrl/reverse').replace(
        queryParameters: {
          'format': 'jsonv2',
          'lat': '$lat',
          'lon': '$lng',
          'addressdetails': '1',
          'zoom': '18',
        },
      );
      final res = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      return parseNominatimReverseBody(res.body, lat: lat, lng: lng);
    } catch (_) {
      return null;
    }
  }

  static Map<String, String> get _headers => const {
    'User-Agent': 'oxro-app/1.0 (food-delivery)',
    'Accept': 'application/json',
  };

  static String _cacheKey(double lat, double lng) =>
      '${lat.toStringAsFixed(4)},${lng.toStringAsFixed(4)}';

  @visibleForTesting
  static List<PhotonSuggestion> parseSearchBody(String body) {
    try {
      final decoded = jsonDecode(body);
      final features = (decoded is Map ? decoded['features'] : null) as List?;
      if (features == null) return const [];
      return features
          .whereType<Map<String, dynamic>>()
          .map(PhotonSuggestion.fromFeature)
          .where((s) => s.latitude != 0 || s.longitude != 0)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  @visibleForTesting
  static PhotonSuggestion? parseReverseBody(String body) {
    try {
      final decoded = jsonDecode(body);
      final features = (decoded is Map ? decoded['features'] : null) as List?;
      if (features == null || features.isEmpty) return null;
      final first = features.first;
      if (first is! Map<String, dynamic>) return null;
      return PhotonSuggestion.fromFeature(first);
    } catch (_) {
      return null;
    }
  }

  @visibleForTesting
  static PhotonSuggestion? parseNominatimReverseBody(
    String body, {
    required double lat,
    required double lng,
  }) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;
      final address =
          (decoded['address'] as Map?)?.cast<String, dynamic>() ??
          const <String, dynamic>{};
      String pick(List<String> keys) {
        for (final k in keys) {
          final v = (address[k] as String?)?.trim() ?? '';
          if (v.isNotEmpty) return v;
        }
        return '';
      }

      final house = pick(const ['house_number']);
      final road = pick(const ['road', 'pedestrian', 'residential']);
      final area = pick(const [
        'neighbourhood',
        'suburb',
        'quarter',
        'city_district',
        'hamlet',
        'village',
      ]);
      final city = pick(const [
        'city',
        'town',
        'village',
        'municipality',
        'county',
      ]);
      final state = pick(const ['state', 'state_district']);
      final pin = pick(const ['postcode']);
      final lineParts = <String>[
        if (house.isNotEmpty) house,
        if (road.isNotEmpty) road,
        if (area.isNotEmpty && area != road) area,
      ];
      final line = lineParts.join(' ').trim();
      final display = ((decoded['display_name'] as String?) ?? '').trim();
      final parts = <String>[
        if (line.isNotEmpty) line,
        if (city.isNotEmpty && city != area) city,
        if (state.isNotEmpty) state,
        if (pin.isNotEmpty) pin,
      ];
      final deduped = <String>[];
      final seen = <String>{};
      for (final p in parts) {
        final key = p.toLowerCase();
        if (seen.add(key)) deduped.add(p);
      }
      final displayName = deduped.isNotEmpty ? deduped.join(', ') : display;
      if (displayName.isEmpty && city.isEmpty && pin.isEmpty) return null;
      return PhotonSuggestion(
        latitude: lat,
        longitude: lng,
        displayName: displayName,
        line: line.isNotEmpty ? line : (area.isNotEmpty ? area : null),
        city: city.isNotEmpty ? city : null,
        state: state.isNotEmpty ? state : null,
        pin: pin.isNotEmpty ? pin : null,
      );
    } catch (_) {
      return null;
    }
  }
}

class _CacheEntry {
  _CacheEntry(this.value) : createdAt = DateTime.now();
  final PhotonSuggestion value;
  final DateTime createdAt;
  bool get isExpired => DateTime.now().difference(createdAt).inMinutes >= 10;
}
