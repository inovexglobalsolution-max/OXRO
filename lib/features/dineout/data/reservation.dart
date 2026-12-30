import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/app/repositories/coupon_repo.dart';
import 'package:oxro/features/dineout/data/dineout_repo.dart';

/// Reservation lifecycle for dineout bookings (free, no platform fee).
enum ReservationStatus { pending, confirmed, cancelled }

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
    required this.date,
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
  final String date;
  final ReservationStatus status;
  final int createdAtMs;

  /// '18 Nov' for display.
  String get dateLabel {
    final d = DateTime.tryParse(date);
    if (d == null) return date;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${months[d.month - 1]}';
  }

  String get distanceLabel => '${distanceKm.toStringAsFixed(1)} km';

  bool get isConfirmed => status == ReservationStatus.confirmed;

  bool get isCancelled => status == ReservationStatus.cancelled;

  Reservation copyWith({ReservationStatus? status, String? id}) {
    return Reservation(
      id: id ?? this.id,
      restaurantId: restaurantId,
      restaurantName: restaurantName,
      restaurantArea: restaurantArea,
      imageUrl: imageUrl,
      distanceKm: distanceKm,
      guests: guests,
      slot: slot,
      date: date,
      status: status ?? this.status,
      createdAtMs: createdAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'restaurantId': restaurantId,
    'restaurantName': restaurantName,
    'restaurantArea': restaurantArea,
    'imageUrl': imageUrl,
    'distanceKm': distanceKm,
    'guests': guests,
    'slot': slot,
    'date': date,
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
      date: (m['date'] as String?) ?? '',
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

  Future<void>? _refreshInFlight;

  List<Reservation> get all => List.unmodifiable(_reservations);

  Reservation? get latest => _reservations.isEmpty ? null : _reservations.first;

  /// Loads persisted reservations (call at splash).
  ///
  /// Always reads the local SharedPreferences cache; when the backend is
  /// reachable it also fetches the customer's server bookings and merges
  /// them (server rows win on id collision), keeping newest first.
  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kCache);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List;
        _reservations
          ..clear()
          ..addAll([
            for (final e in list)
              if (e is Map) Reservation.fromJson(Map<String, dynamic>.from(e)),
          ]);
      }
    } catch (_) {
      // Best-effort cache only.
    }

    if (!CustomerIdentity.networkEnabled) {
      notifyListeners();
      return;
    }
    try {
      final remote = await BookingRepo().list();
      if (remote == null) {
        notifyListeners();
        return;
      }
      final merged = <String, Reservation>{};
      for (final r in _reservations) {
        merged[r.id] = r;
      }
      for (final e in remote) {
        if (e is! Map) continue;
        final id = (e['id'] as String?) ?? '';
        if (id.isEmpty) continue;
        final restaurantId = (e['restaurantId'] as String?) ?? '';
        final info = DineoutRepo.byId(restaurantId);
        final statusName =
            (e['bookingStatus'] as String?)?.toLowerCase() ?? 'confirmed';
        final status = statusName == 'cancelled'
            ? ReservationStatus.cancelled
            : (statusName == 'confirmed'
                  ? ReservationStatus.confirmed
                  : ReservationStatus.pending);
        final createdRaw = e['createdAt'];
        final createdMs = createdRaw is String
            ? (DateTime.tryParse(createdRaw)?.millisecondsSinceEpoch ??
                  DateTime.now().millisecondsSinceEpoch)
            : DateTime.now().millisecondsSinceEpoch;
        merged[id] = Reservation(
          id: id,
          restaurantId: restaurantId,
          restaurantName:
              info?.name ??
              (restaurantId.isEmpty ? 'Reservation' : restaurantId),
          restaurantArea: info?.area ?? '',
          imageUrl: info?.imageUrl ?? '',
          distanceKm: info?.distanceKm ?? 0,
          guests: (e['guests'] as num?)?.toInt() ?? 2,
          slot: (e['slot'] as String?) ?? '',
          date: (e['bookingDate'] as String?) ?? '',
          status: status,
          createdAtMs: createdMs,
        );
      }
      final list = merged.values.toList()
        ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      _reservations
        ..clear()
        ..addAll(list.take(20));
      await _persist().timeout(const Duration(seconds: 2), onTimeout: () {});
      notifyListeners();
    } catch (_) {
      // Offline / server error — keep local only.
      notifyListeners();
    }
  }

  /// Pull-to-refresh: refetches server bookings and merges them
  /// (server rows win on id collision, newest first, top 20) exactly
  /// like [load]'s remote half — without re-reading prefs or clearing
  /// first. On failure the reservations on screen stay untouched.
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
      final remote = await BookingRepo().list();
      if (remote == null) return;
      final merged = <String, Reservation>{};
      for (final r in _reservations) {
        merged[r.id] = r;
      }
      for (final e in remote) {
        if (e is! Map) continue;
        final id = (e['id'] as String?) ?? '';
        if (id.isEmpty) continue;
        final restaurantId = (e['restaurantId'] as String?) ?? '';
        final info = DineoutRepo.byId(restaurantId);
        final statusName =
            (e['bookingStatus'] as String?)?.toLowerCase() ?? 'confirmed';
        final status = statusName == 'cancelled'
            ? ReservationStatus.cancelled
            : (statusName == 'confirmed'
                  ? ReservationStatus.confirmed
                  : ReservationStatus.pending);
        final createdRaw = e['createdAt'];
        final createdMs = createdRaw is String
            ? (DateTime.tryParse(createdRaw)?.millisecondsSinceEpoch ??
                  DateTime.now().millisecondsSinceEpoch)
            : DateTime.now().millisecondsSinceEpoch;
        merged[id] = Reservation(
          id: id,
          restaurantId: restaurantId,
          restaurantName:
              info?.name ??
              (restaurantId.isEmpty ? 'Reservation' : restaurantId),
          restaurantArea: info?.area ?? '',
          imageUrl: info?.imageUrl ?? '',
          distanceKm: info?.distanceKm ?? 0,
          guests: (e['guests'] as num?)?.toInt() ?? 2,
          slot: (e['slot'] as String?) ?? '',
          date: (e['bookingDate'] as String?) ?? '',
          status: status,
          createdAtMs: createdMs,
        );
      }
      final list = merged.values.toList()
        ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      _reservations
        ..clear()
        ..addAll(list.take(20));
      await _persist().timeout(const Duration(seconds: 2), onTimeout: () {});
      notifyListeners();
    } catch (_) {
      // Offline / server error — keep the reservations on screen.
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

  /// Marks a reservation cancelled (keeps it in the list, greyed).
  Future<void> cancel(String id) async {
    final index = _reservations.indexWhere((r) => r.id == id);
    if (index < 0) return;
    final current = _reservations[index];
    if (current.status == ReservationStatus.cancelled) {
      await _persist().timeout(const Duration(seconds: 2), onTimeout: () {});
      return;
    }
    _reservations[index] = current.copyWith(
      status: ReservationStatus.cancelled,
    );
    await _persist().timeout(const Duration(seconds: 2), onTimeout: () {});
    notifyListeners();
  }

  /// Count of reservations that are still active (not cancelled).
  int get activeCount => _reservations
      .where((r) => r.status != ReservationStatus.cancelled)
      .length;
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
    required String date,
  }) async {
    var status = ReservationStatus.confirmed;
    var id = 'bkg_${DateTime.now().millisecondsSinceEpoch}';
    if (CustomerIdentity.networkEnabled) {
      try {
        final serverId = await _repo.create(
          restaurantId: restaurantId,
          guests: guests,
          slot: slot,
          bookingDate: date,
        );
        if (serverId.isNotEmpty) {
          status = ReservationStatus.confirmed;
          id = serverId;
        } else {
          status = ReservationStatus.pending;
        }
      } catch (_) {
        status = ReservationStatus.pending;
      }
    }
    final reservation = Reservation(
      id: id,
      restaurantId: restaurantId,
      restaurantName: restaurantName,
      restaurantArea: restaurantArea,
      imageUrl: imageUrl,
      distanceKm: distanceKm,
      guests: guests,
      slot: slot,
      date: date,
      status: status,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await ReservationStore.instance.add(reservation);
    return reservation;
  }

  /// Cancels a booking — flips locally and fire-and-forgets the server
  /// call (premium-cancel pattern: server errors never block the UI).
  static Future<void> cancel(String id) async {
    // Local flip first — even when the server is unreachable the app
    // shows the booking as cancelled immediately.
    await ReservationStore.instance.cancel(id);
    if (!CustomerIdentity.networkEnabled) return;
    // Best-effort sync; server acks don't block the UI.
    // The booking stays cancelled locally even if the call fails.
    unawaited(_repo.cancel(id));
  }
}
