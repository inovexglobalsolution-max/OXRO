import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/app/repositories/order_rating_repo.dart' as api;
import 'package:oxro/features/orders/data/order_rating.dart';

/// Device cache + server sync for delivered-order ratings.
/// One merged record per order: the partner and restaurant screens each
/// fill their own half, so submitting one never erases the other.
class OrderRatingStore extends ChangeNotifier {
  OrderRatingStore._();

  static final OrderRatingStore instance = OrderRatingStore._();

  static const _kMine = 'oxro_order_ratings_v1';

  final Map<String, OrderRating> _mine = {};

  Future<void>? _refreshInFlight;

  @visibleForTesting
  static void resetForTests() {
    instance._mine.clear();
    instance.notifyListeners();
  }

  Future<void> load() async {
    if (CustomerIdentity.networkEnabled) {
      try {
        final remote = await api.OrderRatingRepo().list();
        if (remote != null && remote.isNotEmpty) {
          _mine.clear();
          for (final e in remote) {
            if (e is! Map<String, dynamic>) continue;
            final r = OrderRating.fromJson(e);
            if (r.orderId.isNotEmpty) _mine[r.orderId] = r;
          }
          notifyListeners();
          await _persist();
          return;
        }
      } catch (_) {
        // Offline — the local cache stays authoritative.
      }
    }
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kMine);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List;
      for (final e in list) {
        if (e is! Map<String, dynamic>) continue;
        final r = OrderRating.fromJson(e);
        if (r.orderId.isNotEmpty) _mine[r.orderId] = r;
      }
      notifyListeners();
    } catch (_) {
      // Best-effort cache only.
    }
  }

  /// Pull-to-refresh: refetches ratings without clearing the cache
  /// first. Empty/failed responses keep the ratings already shown.
  Future<void> refresh() {
    final inflight = _refreshInFlight;
    if (inflight != null) return inflight;
    if (!CustomerIdentity.networkEnabled) return Future<void>.value();
    final future = _refreshRemote();
    _refreshInFlight = future;
    return future.whenComplete(() {
      if (identical(_refreshInFlight, future)) _refreshInFlight = null;
    });
  }

  Future<void> _refreshRemote() async {
    try {
      final remote = await api.OrderRatingRepo().list();
      if (remote == null || remote.isEmpty) return;
      _mine.clear();
      for (final e in remote) {
        if (e is! Map<String, dynamic>) continue;
        final r = OrderRating.fromJson(e);
        if (r.orderId.isNotEmpty) _mine[r.orderId] = r;
      }
      notifyListeners();
      await _persist();
    } catch (_) {
      // Offline — keep the ratings already on screen.
    }
  }

  Future<void> _persist() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
        _kMine,
        jsonEncode([for (final r in _mine.values) r.toJson()]),
      );
    } catch (_) {
      // Best-effort cache only.
    }
  }

  OrderRating? forOrder(String orderId) => _mine[orderId];

  bool hasPartnerRated(String orderId) =>
      _mine[orderId]?.hasPartnerRating ?? false;

  bool hasRestaurantRated(String orderId) =>
      _mine[orderId]?.hasRestaurantRating ?? false;

  Future<OrderRating> submitPartner({
    required String orderId,
    required int stars,
    required List<String> tags,
    required String note,
    String? partnerId,
    String partnerName = '',
    String? restaurantId,
    String restaurantName = '',
    int tipPaise = 0,
    String tipUtr = '',
    String tipStatus = '',
  }) async {
    final prev = _mine[orderId];
    final next = OrderRating(
      orderId: orderId,
      restaurantId: restaurantId ?? prev?.restaurantId,
      restaurantName: restaurantName.isEmpty
          ? prev?.restaurantName ?? ''
          : restaurantName,
      partnerId: partnerId ?? prev?.partnerId,
      partnerName: partnerName.isEmpty ? prev?.partnerName ?? '' : partnerName,
      restaurantStars: prev?.restaurantStars ?? 0,
      partnerStars: stars.clamp(0, 5),
      restaurantTags: prev?.restaurantTags ?? const [],
      partnerTags: List.unmodifiable(tags),
      restaurantNote: prev?.restaurantNote ?? '',
      partnerNote: note.trim(),
      dishStars: prev?.dishStars ?? const {},
      photoPaths: prev?.photoPaths ?? const [],
      tipPaise: tipPaise > 0 ? tipPaise : prev?.tipPaise ?? 0,
      tipUtr: tipUtr.isEmpty ? prev?.tipUtr ?? '' : tipUtr,
      tipStatus: tipStatus.isEmpty ? prev?.tipStatus ?? '' : tipStatus,
      ratedAt: DateTime.now(),
    );
    _mine[orderId] = next;
    notifyListeners();
    _persist();
    _sync(next);
    return next;
  }

  Future<OrderRating> submitRestaurant({
    required String orderId,
    required int stars,
    required List<String> tags,
    required String note,
    String? restaurantId,
    String restaurantName = '',
    String? partnerId,
    String partnerName = '',
    required Map<int, int> dishStars,
    required List<String> photoPaths,
  }) async {
    final prev = _mine[orderId];
    final next = OrderRating(
      orderId: orderId,
      restaurantId: restaurantId ?? prev?.restaurantId,
      restaurantName: restaurantName.isEmpty
          ? prev?.restaurantName ?? ''
          : restaurantName,
      partnerId: partnerId ?? prev?.partnerId,
      partnerName: partnerName.isEmpty ? prev?.partnerName ?? '' : partnerName,
      restaurantStars: stars.clamp(0, 5),
      partnerStars: prev?.partnerStars ?? 0,
      restaurantTags: List.unmodifiable(tags),
      partnerTags: prev?.partnerTags ?? const [],
      restaurantNote: note.trim(),
      partnerNote: prev?.partnerNote ?? '',
      dishStars: Map.unmodifiable(dishStars),
      photoPaths: List.unmodifiable(photoPaths),
      tipPaise: prev?.tipPaise ?? 0,
      tipUtr: prev?.tipUtr ?? '',
      tipStatus: prev?.tipStatus ?? '',
      ratedAt: DateTime.now(),
    );
    _mine[orderId] = next;
    notifyListeners();
    _persist();
    _sync(next);
    return next;
  }

  void _sync(OrderRating rating) {
    if (!CustomerIdentity.networkEnabled) return;
    unawaited(() async {
      try {
        await api.OrderRatingRepo().upsert(rating);
      } catch (_) {
        // Local cache remains authoritative; a later sync can retry.
      }
    }());
  }

  /// Weighted average with the user's own restaurant ratings overlaid on
  /// the catalogue rating. Keeps the seeded mean intact.
  double adjustedRestaurantRating({
    required String restaurantId,
    required double base,
    required int baseCount,
    String? restaurantName,
  }) {
    var sum = 0;
    var added = 0;
    for (final r in _mine.values) {
      if (!r.hasRestaurantRating) continue;
      if (r.restaurantId != null && r.restaurantId!.isNotEmpty) {
        if (r.restaurantId != restaurantId) continue;
      } else if (restaurantName != null && restaurantName.isNotEmpty) {
        if (r.restaurantName != restaurantName) continue;
      } else {
        continue;
      }
      sum += r.restaurantStars;
      added++;
    }
    return _weighted(base, baseCount, sum, added);
  }

  /// Partner ratings match by id when the tracking feed supplies one,
  /// otherwise by the displayed partner name.
  double adjustedPartnerRating({
    String? partnerId,
    String? partnerName,
    required double base,
    required int baseCount,
  }) {
    var sum = 0;
    var added = 0;
    for (final r in _mine.values) {
      if (!r.hasPartnerRating) continue;
      if (partnerId != null && partnerId.isNotEmpty) {
        if (r.partnerId != partnerId) continue;
      } else if (partnerName != null && partnerName.isNotEmpty) {
        if (r.partnerName != partnerName) continue;
      } else {
        continue;
      }
      sum += r.partnerStars;
      added++;
    }
    return _weighted(base, baseCount, sum, added);
  }

  static double _weighted(double base, int baseCount, int sum, int added) {
    if (added == 0) return base;
    final weight = baseCount < 1 ? 1 : baseCount;
    final value = (base * weight + sum) / (weight + added);
    return (value * 10).round() / 10;
  }
}
