import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/app/repositories/offer_repo.dart';
import 'package:oxro/features/offers/data/restaurant_offer.dart';

/// Live restaurant-partner offers + unread badge state.
///
/// Updates on splash, app resume, opening the Offers screen and every 60s
/// while the app is foregrounded. No demo rows are seeded in production.
class OfferStore extends ChangeNotifier with WidgetsBindingObserver {
  OfferStore._({OfferRepo? repo}) : _repo = repo ?? OfferRepo();

  static final OfferStore instance = OfferStore._();

  OfferRepo _repo;
  List<RestaurantOffer> _offers = const [];
  bool _loading = false;
  bool _loaded = false;
  String? _error;
  Timer? _timer;
  bool _observing = false;

  List<RestaurantOffer> get offers => List.unmodifiable(_offers);
  bool get loading => _loading;
  bool get loaded => _loaded;
  String? get error => _error;
  int get unreadCount => _offers.where((o) => o.unread).length;
  bool get hasUnread => unreadCount > 0;

  /// Pulls the current active offers. Safe to call repeatedly.
  Future<void> load() => refresh();

  Future<void> refresh() async {
    if (!CustomerIdentity.networkEnabled) {
      _loaded = true;
      notifyListeners();
      return;
    }
    if (_loading) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final remote = await _repo.list();
      if (remote == null) {
        throw Exception('offers_unavailable');
      }
      final next = <RestaurantOffer>[];
      for (final row in remote) {
        if (row is! Map) continue;
        final offer = RestaurantOffer.fromJson(Map<String, dynamic>.from(row));
        if (offer.id.isNotEmpty && offer.title.isNotEmpty) next.add(offer);
      }
      _offers = next;
    } catch (_) {
      _error = 'Could not load offers. Pull to refresh or try again.';
    } finally {
      _loading = false;
      _loaded = true;
      notifyListeners();
    }
  }

  /// Marks every currently visible offer as seen. The badge clears
  /// immediately; the server watermark keeps it cleared across devices.
  Future<void> markAllSeen() async {
    final unread = _offers.where((o) => o.unread).toList();
    if (unread.isEmpty) return;
    final ids = unread.map((o) => o.id).toList();
    _offers = [
      for (final offer in _offers)
        unread.any((u) => u.id == offer.id)
            ? offer.copyWith(unread: false)
            : offer,
    ];
    notifyListeners();
    if (!CustomerIdentity.networkEnabled) return;
    try {
      await _repo.markSeen(offerIds: ids);
    } catch (_) {
      // Best-effort: a later refresh will reconcile with the server.
    }
  }

  /// Starts the 60s foreground poll + app-resume refresh.
  void startPolling() {
    if (!CustomerIdentity.networkEnabled || _timer != null) return;
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      unawaited(refresh());
    });
    unawaited(refresh());
  }

  void stopPolling() {
    _timer?.cancel();
    _timer = null;
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }

  @visibleForTesting
  void setForTests(
    List<RestaurantOffer> offers, {
    OfferRepo? repo,
    String? error,
  }) {
    _offers = List.of(offers);
    _repo = repo ?? _repo;
    _error = error;
    _loading = false;
    _loaded = true;
    notifyListeners();
  }

  @visibleForTesting
  void resetForTests() {
    _offers = const [];
    _error = null;
    _loading = false;
    _loaded = false;
    stopPolling();
    notifyListeners();
  }
}
