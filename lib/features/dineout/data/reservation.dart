import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/app/repositories/coupon_repo.dart';

/// Reservation lifecycle for dineout bookings (free, no platform fee).
enum ReservationStatus { pending, confirmed }

class Reservation {
  const Reservation({
    required this.id,
    required this.restaurantId,
    required this.restaurantName,
    required this.restaurantArea,
    required this.imageUrl,
    required this.distanceKm,
    required this.guests,
    required this.slot,
    required this.status,
    required this.createdAtMs,
  });

  final String id;

  final String restaurantId;
  final String restaurantName;
  final String restaurantArea;
  final String imageUrl;
  final double distanceKm;

  final int guests;
  final String slot;
  final ReservationStatus status;
  final int createdAtMs;

  String get distanceLabel => '${distanceKm.toStringAsFixed(1)} km';

  bool get isConfirmed => status == ReservationStatus.confirmed;

  Map<String, dynamic> toJson() => {
    'id': id,
    'restaurantId': restaurantId,
    'restaurantName': restaurantName,
    'restaurantArea': restaurantArea,
    'imageUrl': imageUrl,
    'distanceKm': distanceKm,
    'guests': guests,
    'slot': slot,
    'status': status.name,
    'createdAtMs': createdAtMs,
  };

  factory Reservation.fromJson(Map<String, dynamic> m) {
    final statusName = m['status'] as String? ?? 'confirmed';
    final status = ReservationStatus.values
        .cast<ReservationStatus?>()
        .firstWhere(
          (s) => s?.name == statusName,
          orElse: () => ReservationStatus.pending,
        )!;
    return Reservation(
      id: (m['id'] as String?) ?? '',
      restaurantId: (m['restaurantId'] as String?) ?? '',
      restaurantName: (m['restaurantName'] as String?) ?? '',
      restaurantArea: (m['restaurantArea'] as String?) ?? '',
      imageUrl: (m['imageUrl'] as String?) ?? '',
      distanceKm: (m['distanceKm'] as num?)?.toDouble() ?? 0,
      guests: (m['guests'] as num?)?.toInt() ?? 2,
      slot: (m['slot'] as String?) ?? '',
      status: status,
      createdAtMs: (m['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// App-wide reservations (in-memory + SharedPreferences).
///
/// Newest first. The server is the source of truth when reachable —
/// [ReservationService.create] books with the backend first and falls
/// back to a local booking under FLUTTER_TEST / offline.
class ReservationStore extends ChangeNotifier {
  ReservationStore._();

  static final ReservationStore instance = ReservationStore._();

  static const _kCache = 'oxro_reservations_v1';

  static void resetForTests() {
    instance._reservations.clear();
    instance.notifyListeners();
  }

  final List<Reservation> _reservations = [];

  List<Reservation> get all => List.unmodifiable(_reservations);

  Reservation? get latest => _reservations.isEmpty ? null : _reservations.first;

  /// Loads persisted reservations (call at splash).
  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kCache);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List;
      _reservations
        ..clear()
        ..addAll([
          for (final e in list)
            if (e is Map) Reservation.fromJson(Map<String, dynamic>.from(e)),
        ]);
      notifyListeners();
    } catch (_) {
      // Best-effort cache only.
    }
  }

  Future<void> _persist() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
        _kCache,
        jsonEncode([for (final r in _reservations) r.toJson()]),
      );
    } catch (_) {
      // Best-effort cache only.
    }
  }

  Future<void> add(Reservation reservation) async {
    _reservations.insert(0, reservation);
    while (_reservations.length > 20) {
      _reservations.removeLast();
    }
    // Under flutter_test the platform channel never answers — cap the
    // persist so a missing mock can never hang a booking.
    await _persist().timeout(const Duration(seconds: 2), onTimeout: () {});
    notifyListeners();
  }
}

/// Creates reservations against the backend (free booking), falling back
/// to a local booking when offline / under FLUTTER_TEST.
class ReservationService {
  ReservationService._();

  static final BookingRepo _repo = BookingRepo();

  static Future<Reservation> create({
    required String restaurantId,
    required String restaurantName,
    required String restaurantArea,
    required String imageUrl,
    required double distanceKm,
    required int guests,
    required String slot,
  }) async {
    var status = ReservationStatus.confirmed;
    if (CustomerIdentity.networkEnabled) {
      try {
        final ok = await _repo.create(
          restaurantId: restaurantId,
          guests: guests,
          slot: slot,
        );
        status = ok ? ReservationStatus.confirmed : ReservationStatus.pending;
      } catch (_) {
        status = ReservationStatus.pending;
      }
    }
    final reservation = Reservation(
      id: 'bkg_${DateTime.now().millisecondsSinceEpoch}',
      restaurantId: restaurantId,
      restaurantName: restaurantName,
      restaurantArea: restaurantArea,
      imageUrl: imageUrl,
      distanceKm: distanceKm,
      guests: guests,
      slot: slot,
      status: status,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await ReservationStore.instance.add(reservation);
    return reservation;
  }
}
