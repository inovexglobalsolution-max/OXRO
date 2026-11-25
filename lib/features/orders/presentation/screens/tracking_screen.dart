import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:oxro_pricing/oxro_pricing.dart';

import 'package:latlong2/latlong.dart' as latlng;
import 'package:oxro/app/data/food_media.dart';
import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/app/repositories/order_repo.dart';
import 'package:oxro/app/routing/directions_client.dart';
import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/app/widgets/press_scale.dart';
import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/categories/presentation/screens/sub_category_screen.dart';
import 'package:oxro/features/help/presentation/screens/help_screen.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/delivery_audio_service.dart';
import 'package:oxro/features/orders/data/delivery_instructions.dart';
import 'package:oxro/features/orders/data/delivery_instructions_store.dart';
import 'package:oxro/features/orders/data/order_pricing.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/screens/order_chat_screen.dart';
import 'package:oxro/features/orders/presentation/screens/order_details_screen.dart';
import 'package:oxro/features/premium/data/premium_store.dart';
import 'package:oxro/features/premium/presentation/screens/premium_screen.dart';
import 'package:oxro/features/restaurants/data/restaurant.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';
import 'package:oxro/features/restaurants/presentation/screens/restaurant_screen.dart';

const _blue = Color(0xFF1769FF);
const _blueDeep = Color(0xFF0D47C9);

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key, required this.orderId});

  final String orderId;

  /// Test seam — replaces the network+realtime flow with a fixed payload
  /// so widget tests stay deterministic offline.
  @visibleForTesting
  static LiveTracking? debugTrackingOverride;

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen>
    with TickerProviderStateMixin {
  final _repo = OrderRepo();
  final _directions = DirectionsClient();
  final _scroll = ScrollController();

  ml.MapLibreMapController? _mapController;
  bool _mapStyleReady = false;
  final _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _mapOnline = true;
  Timer? _poll;
  LiveTracking? _live;
  List<Map<String, dynamic>> _messages = const [];
  List<latlng.LatLng> _routePoints = const [];
  double? _routeDistanceKm;
  int? _routeDurationMin;
  latlng.LatLng? _displayedPartner;

  bool _loading = true;
  String? _trackingError;

  int _lastRouteLatE6 = 0;
  int _lastRouteLngE6 = 0;

  final _customInstructionController = TextEditingController();
  final _audio = DeliveryAudioService.instance;
  DeliveryInstructions _draft = const DeliveryInstructions();
  bool _customTile = false;
  bool _savingInstructions = false;
  String? _instructionError;
  final ValueNotifier<double> _collapse = ValueNotifier(0);
  late final AnimationController _entry;

  @override
  void initState() {
    super.initState();
    _entry = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _scroll.addListener(_onScroll);
    unawaited(DeliveryInstructionsStore.instance.load());
    _watchConnectivity();
    _poll = Timer.periodic(const Duration(seconds: 15), (_) => _refreshLive());
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _refreshLive(force: true),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    _connSub?.cancel();
    _customInstructionController.dispose();
    _entry.dispose();
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    _collapse.dispose();
    super.dispose();
  }

  /// Tracks connectivity so the live map swaps to the existing offline
  /// card immediately on disconnect and recovers automatically on reconnect.
  /// Plugin calls are guarded — under `flutter test` the platform channel
  /// is absent and the map stays in its default online state.
  Future<void> _watchConnectivity() async {
    try {
      final initial = await _connectivity.checkConnectivity();
      final online = _anyOnline(initial);
      if (mounted && online != _mapOnline) {
        setState(() => _mapOnline = online);
      } else {
        _mapOnline = online;
      }
    } catch (_) {
      _mapOnline = true;
    }
    try {
      _connSub = _connectivity.onConnectivityChanged.listen(
        (results) => _onConnectivityChanged(_anyOnline(results)),
        onError: (_) {},
      );
    } catch (_) {
      _connSub = null;
    }
  }

  static bool _anyOnline(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  void _onConnectivityChanged(bool online) {
    if (!mounted || online == _mapOnline) return;
    setState(() => _mapOnline = online);
    if (online) _refreshLive(force: true);
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final t = (_scroll.offset / 72).clamp(0.0, 1.0);
    if ((_collapse.value - t).abs() > 0.01) _collapse.value = t;
  }

  Future<void> _refreshLive({bool force = false}) async {
    final override = TrackingScreen.debugTrackingOverride;
    if (override != null) {
      if (mounted) {
        setState(() {
          _live = override;
          _loading = false;
        });
        final remote = override.deliveryInstructionDetails;
        if (remote != null && remote.hasAny) {
          unawaited(
            DeliveryInstructionsStore.instance.apply(widget.orderId, remote),
          );
        }
      }
      return;
    }
    if (!CustomerIdentity.networkEnabled) {
      // Widget tests run offline — no network, render the store order.
      if (mounted) setState(() => _loading = false);
      return;
    }
    final live = await _repo.fetchLiveTracking(widget.orderId);
    if (!mounted) return;
    if (live == null) {
      setState(() {
        _loading = false;
        _trackingError = 'Live tracking unavailable — check your connection';
      });
      return;
    }
    final prevPartner = _live?.partnerLat != null && _live?.partnerLng != null
        ? latlng.LatLng(_live!.partnerLat!, _live!.partnerLng!)
        : null;
    setState(() {
      _live = live;
      _loading = false;
      _trackingError = null;
    });
    final remote = live.deliveryInstructionDetails;
    if (remote != null && remote.hasAny) {
      unawaited(
        DeliveryInstructionsStore.instance.apply(widget.orderId, remote),
      );
    }
    final messages = await _repo.fetchMessages(widget.orderId);
    if (mounted) setState(() => _messages = messages);
    final newPartner = live.partnerLat != null && live.partnerLng != null
        ? latlng.LatLng(live.partnerLat!, live.partnerLng!)
        : null;
    if (newPartner != null) {
      _animatePartnerMarkerTo(newPartner, prevPartner);
      _maybeRefreshRoute(newPartner, live);
    }
  }

  void _animatePartnerMarkerTo(latlng.LatLng target, latlng.LatLng? from) {
    if (from == null ||
        (from.latitude == target.latitude &&
            from.longitude == target.longitude)) {
      setState(() => _displayedPartner = target);
      _syncMapLayers();
      return;
    }
    final start = _displayedPartner ?? from;
    _displayedPartner = target;

    // Cheap tween: step through 8 interpolated positions for smooth movement.
    const steps = 8;
    var i = 0;
    Timer.periodic(const Duration(milliseconds: 60), (timer) {
      i += 1;
      final t = (i / steps).clamp(0.0, 1.0);
      final eased = Curves.easeInOut.transform(t);
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _displayedPartner = latlng.LatLng(
          start.latitude + (target.latitude - start.latitude) * eased,
          start.longitude + (target.longitude - start.longitude) * eased,
        );
      });
      _syncMapLayers();
      if (i >= steps) timer.cancel();
    });
  }

  Future<void> _maybeRefreshRoute(
    latlng.LatLng partner,
    LiveTracking live,
  ) async {
    final customerLat = live.customerLat;
    final customerLng = live.customerLng;
    if (customerLat == null || customerLng == null) return;
    final latE6 = (partner.latitude * 1e6).round();
    final lngE6 = (partner.longitude * 1e6).round();
    final canRefresh =
        _routePoints.isEmpty ||
        (latE6 - _lastRouteLatE6).abs() >= 800 ||
        (lngE6 - _lastRouteLngE6).abs() >= 800;
    if (!canRefresh) return;
    _lastRouteLatE6 = latE6;
    _lastRouteLngE6 = lngE6;
    final customer = latlng.LatLng(customerLat, customerLng);
    final route = await _directions.route(partner, customer);
    if (!mounted || route == null) return;
    setState(() {
      _routePoints = route.points;
      _routeDistanceKm = route.distanceKm;
      _routeDurationMin = route.durationMinutes;
    });
    _syncMapLayers();
  }

  // ─── helpers ────────────────────────────────────────────────

  static int _doneCount(OrderStatus status) => switch (status) {
    OrderStatus.processing => 1,
    OrderStatus.shipped => 3,
    OrderStatus.outForDelivery => 4,
    OrderStatus.delivered => 5,
    OrderStatus.cancelled => 1,
  };

  static String _headline(OrderStatus status) => switch (status) {
    OrderStatus.processing => 'Order confirmed',
    OrderStatus.shipped => 'Being Prepared',
    OrderStatus.outForDelivery => 'On the way',
    OrderStatus.delivered => 'Delivered',
    OrderStatus.cancelled => 'Cancelled',
  };

  static String _statusPill(OrderStatus status) => switch (status) {
    OrderStatus.delivered => 'COMPLETED',
    OrderStatus.cancelled => 'CLOSED',
    _ => 'ON-TIME',
  };

  static String _addressLine(Address? address) {
    if (address == null) return 'Add a delivery address';
    return '${address.line}, ${address.city} — ${address.pin}';
  }

  static String? _savingsText(OrderBill? bill) {
    if (bill == null) return null;
    if (bill.discountPaise > 0) {
      return '${Money.inr(bill.discountPaise)} saved on this order';
    }
    if (bill.deliveryPaise == 0) return 'Free delivery applied on this order';
    return null;
  }

  static String _paymentLabel(String? s) => switch (s) {
    'paid' => 'Paid',
    'pending' => 'Pending',
    _ => 'Pending',
  };

  int _etaMinutes() {
    final live = _live;
    if (live != null && live.estimatedArrivalMinutes > 0) {
      return live.estimatedArrivalMinutes;
    }
    final st = OrderStore.instance.statusOf(widget.orderId);
    final order = OrderStore.instance.byId(widget.orderId);
    final kitchen = order?.restaurantId == null
        ? null
        : RestaurantRepo.byId(order!.restaurantId!);
    final base = kitchen?.etaMinutes ?? 30;
    return st == OrderStatus.outForDelivery ? 12 : base;
  }

  Future<void> _openHelp() async {
    pushScreen(context, HelpScreen(orderId: widget.orderId));
  }

  void _openRestaurant(String? id) {
    if (id == null || id.isEmpty || RestaurantRepo.byId(id) == null) return;
    pushScreen(context, RestaurantScreen(restaurantId: id));
  }

  void _openOrderDetails() {
    pushScreen(context, OrderDetailsScreen(orderId: widget.orderId));
  }

  void _openChat() {
    final name = _live?.partnerName;
    pushScreen(
      context,
      OrderChatScreen(orderId: widget.orderId, partnerName: name),
    );
  }

  Future<void> _callPartner() async {
    final phone = _live?.partnerPhone?.trim();
    if (phone == null || phone.isEmpty) {
      showOxroSnack(context, 'Delivery partner number not available yet');
      return;
    }
    final normalized = phone.startsWith('+') ? phone : '+91$phone';
    final uri = Uri.parse('tel:$normalized');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
      return;
    }
    if (!mounted) return;
    showOxroSnack(context, 'Could not place the call');
  }

  bool _instructionsOpen = false;

  Widget _in(double start, Widget child) {
    return AnimatedBuilder(
      animation: _entry,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(
          ((_entry.value - start) / (1 - start)).clamp(0.0, 1.0),
        );
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }

  // ─── screen ────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final store = OrderStore.instance;
    final order = store.byId(widget.orderId);
    final status = store.statusOf(widget.orderId);
    final kitchenId = order?.restaurantId;
    final kitchenName = order?.kitchenName;
    final restaurant = kitchenId == null
        ? null
        : RestaurantRepo.byId(kitchenId);
    final address = AddressStore.instance.address;
    final eta = _etaMinutes();
    final progress = status == OrderStatus.cancelled
        ? 0.18
        : (_doneCount(status) / 5).clamp(0.0, 1.0);
    final payable =
        order?.payablePaise ??
        (order == null
            ? 0
            : order.products.fold<int>(0, (s, p) => s + p.price) * 100);
    final itemCount = order?.products.length ?? 0;
    final firstItem = order?.products.isNotEmpty == true
        ? order!.products.first.name
        : 'Order items';
    final savings = _savingsText(order?.bill);
    final headerHeight = context.rs(150);
    final live = _live;

    return Scaffold(
      backgroundColor: OxroColors.pageBg,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            SingleChildScrollView(
              key: const ValueKey('track_screen'),
              controller: _scroll,
              padding: EdgeInsets.only(top: headerHeight + 6, bottom: 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: context.maxContentW),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _in(0.02, _messageCard(context)),
                      SizedBox(height: context.rs(12)),
                      _in(
                        0,
                        _mapCard(
                          context,
                          status: status,
                          eta: eta,
                          live: live,
                          orderId: widget.orderId,
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: context.padX),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(height: context.rs(12)),
                            _in(0.06, _adCard(context)),
                            SizedBox(height: context.rs(12)),
                            _in(
                              0.08,
                              _restaurantCard(
                                context,
                                status: status,
                                kitchenId: kitchenId,
                                kitchenName: kitchenName,
                                restaurant: restaurant,
                              ),
                            ),
                            SizedBox(height: context.rs(12)),
                            _in(
                              0.1,
                              _partnerCard(context, status: status, live: live),
                            ),
                            SizedBox(height: context.rs(12)),
                            _in(
                              0.18,
                              _deliveryInstructionsCard(context, status),
                            ),
                            SizedBox(height: context.rs(12)),
                            if (live?.guaranteeEligible == true) ...[
                              _in(0.24, _arrivalGuaranteeCard(live!)),
                              SizedBox(height: context.rs(12)),
                            ],
                            _in(
                              0.32,
                              _trackRow(
                                context,
                                key: const ValueKey('track_address'),
                                icon: Icons.location_on_outlined,
                                iconColor: OxroColors.royalBlue,
                                title:
                                    'Delivering to ${address?.label ?? 'Home'}',
                                subtitle: _addressLine(address),
                              ),
                            ),
                            const _DashedDivider(),
                            _in(
                              0.4,
                              _orderSummaryRow(
                                context,
                                payable: payable,
                                itemCount: itemCount,
                                firstItem: firstItem,
                                statusPill: _statusPill(status),
                                savings: savings,
                                paymentStatus: _paymentLabel(
                                  order?.paymentStatus,
                                ),
                              ),
                            ),
                            if (savings != null) ...[
                              SizedBox(height: context.rs(8)),
                              _savingsTile(savings),
                            ],
                            const _DashedDivider(),
                            _in(0.52, _helpSupportRow(context)),
                            SizedBox(height: context.rs(14)),
                            _in(0.58, _promoSection(context)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _header(
                context,
                status: status,
                eta: eta,
                progress: progress,
                height: headerHeight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── header ────────────────────────────────────────────────

  String _liveStatusText(OrderStatus status) {
    final raw = _live?.status.trim().toLowerCase();
    if (raw != null && raw.isNotEmpty) {
      final known = switch (raw) {
        'processing' => 'Order confirmed',
        'shipped' => 'Being Prepared',
        'outfordelivery' => 'On the way',
        'delivered' => 'Delivered',
        'cancelled' => 'Cancelled',
        _ => null,
      };
      if (known != null) return known;
    }
    return _headline(status);
  }

  String _withHeadlineEmoji(String text) {
    final clean = text.replaceAll('🤟', '').trimRight();
    return '$clean 🤟';
  }

  String _liveBigHeadline(OrderStatus status, String headline) =>
      _withHeadlineEmoji(headline);

  Widget _header(
    BuildContext context, {
    required OrderStatus status,
    required int eta,
    required double progress,
    required double height,
  }) {
    return ValueListenableBuilder<double>(
      valueListenable: _collapse,
      builder: (context, t, _) {
        final collapsed = t > 0.02;
        final headline = _liveStatusText(status);
        final statusLine = '$eta Mins left • $headline';
        final bigHeadline = _liveBigHeadline(status, headline);
        final contentWidth = (context.maxContentW - context.rs(96))
            .clamp(140.0, context.maxContentW)
            .toDouble();
        return Container(
          key: const ValueKey('track_header'),
          height: height,
          decoration: const BoxDecoration(
            color: _blue,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_blue, _blueDeep],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                Positioned(
                  right: 0,
                  top: -40,
                  child: Container(
                    width: height * 0.8,
                    height: height * 0.6,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.07),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Positioned(
                  left: context.rs(2),
                  top: context.rs(2),
                  child: IconButton(
                    key: const ValueKey('track_back'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                  ),
                ),
                Positioned(
                  right: context.rs(2),
                  top: context.rs(2),
                  child: IconButton(
                    key: const ValueKey('track_help'),
                    tooltip: 'Help',
                    onPressed: _openHelp,
                    icon: const Icon(
                      Icons.help_outline_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: contentWidth),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(height: context.rs(16)),
                        if (!collapsed) ...[
                          Text(
                            'OXRO',
                            key: const ValueKey('track_brand'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: context.font(12),
                              fontWeight: FontWeight.w800,
                              color: Colors.white.withValues(alpha: 0.85),
                              letterSpacing: 1.6,
                            ),
                          ),
                          SizedBox(height: context.rs(10)),
                          Text(
                            bigHeadline,
                            key: const ValueKey('track_status_visible'),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: context.font(22),
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: context.rs(12)),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.fromBorderSide(
                                BorderSide(
                                  color: Colors.white.withValues(alpha: 0.30),
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _loading
                                      ? Icons.sync_rounded
                                      : Icons.refresh_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Arriving in $eta min',
                                  key: const ValueKey('track_eta_top'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (collapsed)
                          Text(
                            statusLine,
                            key: const ValueKey('track_status'),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: context.font(14),
                              fontWeight: FontWeight.w900,
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Opacity(
                    opacity: (0.4 + 0.6 * t).clamp(0.0, 1.0),
                    child: LinearProgressIndicator(
                      key: const ValueKey('track_header_progress'),
                      value: progress,
                      minHeight: 3,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        status == OrderStatus.outForDelivery
                            ? const Color(0xFFFFF7CC)
                            : Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─── map ───────────────────────────────────────────────────

  Widget _mapCard(
    BuildContext context, {
    required OrderStatus status,
    required int eta,
    required LiveTracking? live,
    required String orderId,
  }) {
    return Container(
      key: const ValueKey('track_map_card'),
      height: context.rs(280),
      decoration: const BoxDecoration(color: Colors.white),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (!CustomerIdentity.networkEnabled || !_mapOnline)
            _mapOfflineFallback()
          else
            _mapLibreMap(live: live),
          // ETA pill overlay
          Positioned(
            left: 10,
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.directions_bike_rounded,
                    size: 14,
                    color: _blue,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _etaPillText(status, eta, live),
                    key: const ValueKey('track_eta_pill'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: _blue,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_trackingError != null)
            Positioned(
              left: 10,
              top: 44,
              right: 10,
              child: Container(
                key: const ValueKey('track_tracking_error'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.shade100),
                ),
                child: Text(
                  _trackingError!,
                  style: TextStyle(fontSize: 11, color: Colors.red.shade700),
                ),
              ),
            ),
          // Recenter button
          Positioned(
            right: 10,
            bottom: 12,
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 3,
              child: InkWell(
                key: const ValueKey('track_recenter'),
                customBorder: const CircleBorder(),
                onTap: _recenterCamera,
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(
                    Icons.center_focus_strong_rounded,
                    size: 18,
                    color: OxroColors.charcoal,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _etaPillText(OrderStatus status, int eta, LiveTracking? live) {
    if (status == OrderStatus.delivered) return 'Delivered';
    if (status == OrderStatus.cancelled) return 'Cancelled';
    if (_routeDistanceKm != null && _routeDurationMin != null) {
      return '${_routeDistanceKm!.toStringAsFixed(1)} km • $_routeDurationMin min';
    }
    if (_routeDistanceKm != null) {
      return '${_routeDistanceKm!.toStringAsFixed(1)} km away';
    }
    return '$eta min ETA';
  }

  Widget _mapLibreMap({required LiveTracking? live}) {
    final customerLat =
        live?.customerLat ?? AddressStore.instance.address?.latitude;
    final customerLng =
        live?.customerLng ?? AddressStore.instance.address?.longitude;
    if (customerLat == null || customerLng == null) {
      return _mapOfflineFallback();
    }
    final customer = ml.LatLng(customerLat, customerLng);
    final displayed = _displayedPartner;
    final partnerLat = live?.partnerLat;
    final partnerLng = live?.partnerLng;
    final ml.LatLng? partner = displayed != null
        ? _toMapLibre(displayed)
        : (partnerLat != null && partnerLng != null
              ? ml.LatLng(partnerLat, partnerLng)
              : null);

    return ml.MapLibreMap(
      styleString: 'https://tiles.openfreemap.org/styles/liberty',
      initialCameraPosition: ml.CameraPosition(target: customer, zoom: 13),
      minMaxZoomPreference: const ml.MinMaxZoomPreference(4, 19),
      attributionEnabled: false,
      compassEnabled: true,
      onMapCreated: (controller) => _mapController = controller,
      onStyleLoadedCallback: () {
        if (!mounted) return;
        _mapStyleReady = true;
        _syncMapLayers();
        _fitCamera(customer, partner);
      },
    );
  }

  ml.LatLng _toMapLibre(latlng.LatLng p) => ml.LatLng(p.latitude, p.longitude);

  Future<void> _syncMapLayers() async {
    final controller = _mapController;
    if (controller == null || !_mapStyleReady || !mounted) return;
    try {
      await controller.clearLines();
      await controller.clearCircles();
      if (_routePoints.length >= 2) {
        await controller.addLine(
          ml.LineOptions(
            geometry: _routePoints.map(_toMapLibre).toList(),
            lineColor: '#FF6A00',
            lineWidth: 5,
          ),
        );
      }
      final customerLat =
          _live?.customerLat ?? AddressStore.instance.address?.latitude;
      final customerLng =
          _live?.customerLng ?? AddressStore.instance.address?.longitude;
      if (customerLat != null && customerLng != null) {
        await controller.addCircle(
          ml.CircleOptions(
            geometry: ml.LatLng(customerLat, customerLng),
            circleRadius: 10,
            circleColor: '#2563EB',
            circleStrokeWidth: 2,
            circleStrokeColor: '#FFFFFF',
          ),
        );
      }
      final partner = _displayedPartner;
      if (partner != null) {
        await controller.addCircle(
          ml.CircleOptions(
            geometry: _toMapLibre(partner),
            circleRadius: 12,
            circleColor: '#FF6A00',
            circleStrokeWidth: 2,
            circleStrokeColor: '#FFFFFF',
          ),
        );
      }
    } catch (_) {}
  }

  Widget _mapOfflineFallback() {
    return Container(
      key: const ValueKey('track_map_unavailable'),
      color: const Color(0xFFEAEFF5),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.map_outlined,
            size: context.rs(46),
            color: OxroColors.muted,
          ),
          const SizedBox(height: 8),
          Text(
            'Map unavailable offline',
            key: const ValueKey('track_map_offline'),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: OxroColors.charcoal,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Connect to load the live map',
            style: TextStyle(fontSize: 11, color: OxroColors.muted),
          ),
        ],
      ),
    );
  }

  void _fitCamera(ml.LatLng customer, ml.LatLng? partner) {
    final controller = _mapController;
    if (controller == null) return;
    if (partner == null ||
        (partner.latitude == customer.latitude &&
            partner.longitude == customer.longitude)) {
      controller.animateCamera(ml.CameraUpdate.newLatLngZoom(customer, 13));
      return;
    }
    final bounds = ml.LatLngBounds(
      southwest: ml.LatLng(
        math.min(customer.latitude, partner.latitude),
        math.min(customer.longitude, partner.longitude),
      ),
      northeast: ml.LatLng(
        math.max(customer.latitude, partner.latitude),
        math.max(customer.longitude, partner.longitude),
      ),
    );
    controller.animateCamera(
      ml.CameraUpdate.newLatLngBounds(
        bounds,
        left: 72,
        top: 72,
        right: 72,
        bottom: 72,
      ),
    );
  }

  void _recenterCamera() {
    final live = _live;
    final customer = AddressStore.instance.address;
    final lat = live?.customerLat ?? customer?.latitude;
    final lng = live?.customerLng ?? customer?.longitude;
    if (lat == null || lng == null) return;
    _mapController?.animateCamera(
      ml.CameraUpdate.newLatLngZoom(ml.LatLng(lat, lng), 14),
    );
  }

  // ─── partner ────────────────────────────────────────────────

  Widget _partnerCard(
    BuildContext context, {
    required OrderStatus status,
    required LiveTracking? live,
  }) {
    final partnerName = live?.partnerName?.trim();
    final hasPartner = partnerName != null && partnerName.isNotEmpty;
    return Container(
      key: const ValueKey('track_partner_card'),
      padding: EdgeInsets.all(context.rs(14)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: OxroColors.border),
        boxShadow: [
          BoxShadow(
            color: OxroColors.charcoal.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              _partnerAvatar(live),
              SizedBox(width: context.rs(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasPartner) ...[
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              partnerName,
                              key: const ValueKey('track_partner_name'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: context.font(15),
                                fontWeight: FontWeight.w900,
                                color: OxroColors.charcoal,
                              ),
                            ),
                          ),
                          if (live?.partnerVerified == true) ...[
                            SizedBox(width: context.rs(4)),
                            const Icon(
                              Icons.verified_rounded,
                              size: 16,
                              color: OxroColors.green,
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: OxroColors.gold,
                          ),
                          Flexible(
                            child: Text(
                              ' ${live?.partnerRating?.toStringAsFixed(1) ?? '4.8'} • ',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: OxroColors.charcoal,
                              ),
                            ),
                          ),
                          Flexible(
                            child: Text(
                              '${live?.partnerCompletedDeliveries ?? 0} deliveries',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: OxroColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (live?.partnerVehicleType != null)
                        Text(
                          '${live!.partnerVehicleType}${live.partnerVehicleNumber == null ? '' : ' • ${live.partnerVehicleNumber}'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: OxroColors.muted,
                          ),
                        ),
                    ] else ...[
                      Text(
                        status == OrderStatus.delivered ||
                                status == OrderStatus.cancelled
                            ? 'Delivery complete'
                            : 'Finding your delivery partner',
                        key: const ValueKey('track_partner_pending'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.font(13.5),
                          fontWeight: FontWeight.w800,
                          color: OxroColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'A partner will be assigned shortly',
                        style: TextStyle(fontSize: 12, color: OxroColors.muted),
                      ),
                    ],
                  ],
                ),
              ),
              _callChatButtons(live),
            ],
          ),
          const Divider(height: 20),
          Row(
            key: const ValueKey('track_tip_row'),
            children: [
              const Icon(Icons.card_giftcard_rounded, size: 18, color: _blue),
              SizedBox(width: context.rs(10)),
              Expanded(
                child: Text(
                  'Thank ${partnerName ?? 'your partner'} by leaving a tip',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.font(12.5),
                    fontWeight: FontWeight.w700,
                    color: OxroColors.charcoal,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: OxroColors.muted),
            ],
          ),
        ],
      ),
    );
  }

  Widget _partnerAvatar(LiveTracking? live) {
    final name = live?.partnerName?.trim();
    final initials = (name == null || name.isEmpty)
        ? '?'
        : name
              .split(' ')
              .where((p) => p.isNotEmpty)
              .take(2)
              .map((p) => p[0].toUpperCase())
              .join();
    final url = live?.partnerPhotoUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return CircleAvatar(
        key: const ValueKey('track_partner_photo'),
        radius: 26,
        backgroundImage: NetworkImage(url),
        backgroundColor: OxroColors.pageBg,
        child: const SizedBox.shrink(),
      );
    }
    return CircleAvatar(
      key: const ValueKey('track_partner_avatar'),
      radius: 26,
      backgroundColor: _blue,
      child: Text(
        initials,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 16,
        ),
      ),
    );
  }

  Widget _callChatButtons(LiveTracking? live) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const ValueKey('track_partner_call'),
          tooltip: 'Call partner',
          onPressed: _callPartner,
          icon: const Icon(
            Icons.call_rounded,
            color: OxroColors.green,
            size: 22,
          ),
        ),
        IconButton(
          key: const ValueKey('track_partner_chat'),
          tooltip: 'Chat with partner',
          onPressed: _openChat,
          icon: const Icon(
            Icons.chat_bubble_outline_rounded,
            color: OxroColors.authBlue,
            size: 22,
          ),
        ),
      ],
    );
  }

  // ─── delivery instructions ─────────────────────────────────

  void _toggleInstructions() {
    final open = !_instructionsOpen;
    setState(() {
      _instructionsOpen = open;
      _instructionError = null;
      if (open) {
        final saved =
            _live?.deliveryInstructionDetails ??
            DeliveryInstructionsStore.instance.get(widget.orderId);
        _draft = saved;
        _customTile = saved.hasCustom;
        _customInstructionController.text = saved.customInstruction ?? '';
      }
    });
    if (!open && (_audio.recording.value || _audio.localPath != null)) {
      unawaited(_audio.discardRecording());
    }
  }

  void _showAudioError(String message) {
    if (!mounted) return;
    setState(() => _instructionError = message);
    showOxroSnack(context, message);
  }

  void _toggleInstruction(String key) {
    setState(() {
      _instructionError = null;
      switch (key) {
        case 'door':
          _draft = _draft.copyWith(
            leaveAtDoor: !_draft.leaveAtDoor,
            leaveWithGuard: false,
          );
        case 'guard':
          _draft = _draft.copyWith(
            leaveWithGuard: !_draft.leaveWithGuard,
            leaveAtDoor: false,
          );
        case 'bell':
          _draft = _draft.copyWith(dontRingBell: !_draft.dontRingBell);
        case 'custom':
          _customTile = !_customTile;
          if (!_customTile) _customInstructionController.clear();
      }
    });
  }

  Future<void> _toggleRecording() async {
    if (_audio.recording.value) {
      await _stopRecording();
      return;
    }
    if (_audio.localPath != null || _draft.audioUrl != null) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace voice instruction?'),
          content: const Text('Your current recording will be deleted.'),
          actions: [
            TextButton(
              key: const ValueKey('di_replace_keep'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep'),
            ),
            FilledButton(
              key: const ValueKey('di_replace_go'),
              style: FilledButton.styleFrom(
                backgroundColor: OxroColors.instructionBlue,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Re-record'),
            ),
          ],
        ),
      );
      if (replace != true || !mounted) return;
      await _audio.discardRecording();
      if (!mounted) return;
      setState(
        () => _draft = _draft.copyWith(
          recordAudio: false,
          audioUrl: null,
          audioDurationMs: null,
        ),
      );
    }
    try {
      await _audio.startRecording();
      if (mounted) {
        setState(() => _draft = _draft.copyWith(recordAudio: true));
      }
    } on DeliveryAudioException catch (e) {
      _showAudioError(e.message);
    }
  }

  Future<void> _stopRecording() async {
    try {
      final seconds = await _audio.stopRecording();
      if (!mounted) return;
      setState(
        () => _draft = _draft.copyWith(
          recordAudio: true,
          audioDurationMs: seconds * 1000,
        ),
      );
    } on DeliveryAudioException catch (e) {
      _showAudioError(e.message);
    }
  }

  Future<void> _deleteRecording() async {
    await _audio.discardRecording();
    if (!mounted) return;
    setState(
      () => _draft = _draft.copyWith(
        recordAudio: false,
        audioUrl: null,
        audioDurationMs: null,
      ),
    );
  }

  Future<void> _playRecording() async {
    try {
      if (_audio.localPath != null) {
        await _audio.playLocal();
      } else if (_draft.audioUrl != null) {
        await _audio.playUrl(_draft.audioUrl!);
      } else {
        throw const DeliveryAudioException('Recording is no longer available.');
      }
    } on DeliveryAudioException catch (e) {
      _showAudioError(e.message);
    }
  }

  Widget _diTile({
    required String key,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool selected,
    VoidCallback? onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: InkWell(
        key: ValueKey(key),
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: EdgeInsets.all(context.rs(10)),
          decoration: BoxDecoration(
            color: selected ? OxroColors.instructionBluePale : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? OxroColors.instructionBlue : OxroColors.border,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(
                    icon,
                    size: 22,
                    color: selected
                        ? OxroColors.instructionBlue
                        : OxroColors.charcoal,
                  ),
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: selected
                          ? OxroColors.instructionBlue
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: selected
                            ? OxroColors.instructionBlue
                            : OxroColors.border,
                      ),
                    ),
                    child: selected
                        ? const Icon(Icons.check, size: 13, color: Colors.white)
                        : null,
                  ),
                ],
              ),
              SizedBox(height: context.rs(8)),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.font(12),
                  fontWeight: FontWeight.w800,
                  color: OxroColors.charcoal,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.font(10),
                  color: OxroColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _audioControls() {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _audio.elapsedSeconds,
        _audio.recording,
        _audio.playing,
      ]),
      builder: (context, _) {
        final recording = _audio.recording.value;
        final label = recording
            ? 'Recording... ${formatAudioDuration(_audio.elapsedSeconds.value)}'
            : 'Voice instruction · ${formatAudioDuration(_audio.elapsedSeconds.value)}';
        return Container(
          padding: EdgeInsets.all(context.rs(10)),
          decoration: BoxDecoration(
            color: OxroColors.instructionBluePale,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: OxroColors.instructionBlue.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.mic_rounded,
                    size: 16,
                    color: recording ? Colors.red : OxroColors.instructionBlue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      key: const ValueKey('di_recording_label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.font(12),
                        fontWeight: FontWeight.w800,
                        color: OxroColors.charcoal,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (recording)
                    FilledButton.icon(
                      key: const ValueKey('di_stop'),
                      onPressed: _stopRecording,
                      style: FilledButton.styleFrom(
                        backgroundColor: OxroColors.instructionBlue,
                      ),
                      icon: const Icon(Icons.stop, size: 16),
                      label: const Text('Stop'),
                    )
                  else ...[
                    FilledButton.icon(
                      key: const ValueKey('di_play'),
                      onPressed: _audio.playing.value ? null : _playRecording,
                      style: FilledButton.styleFrom(
                        backgroundColor: OxroColors.instructionBlue,
                      ),
                      icon: const Icon(Icons.play_arrow, size: 16),
                      label: const Text('Play'),
                    ),
                    if (_audio.playing.value)
                      OutlinedButton.icon(
                        key: const ValueKey('di_pause'),
                        onPressed: _audio.pausePlayback,
                        icon: const Icon(Icons.pause, size: 16),
                        label: const Text('Pause'),
                      ),
                    OutlinedButton.icon(
                      key: const ValueKey('di_delete'),
                      onPressed: _deleteRecording,
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: const Text('Delete'),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('di_rerecord'),
                      onPressed: _toggleRecording,
                      icon: const Icon(Icons.replay, size: 16),
                      label: const Text('Re-record'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _deliveryInstructionsCard(BuildContext context, OrderStatus status) {
    final locked =
        status == OrderStatus.delivered || status == OrderStatus.cancelled;
    final legacy = _live?.deliveryInstructions?.trim();
    final saved =
        _live?.deliveryInstructionDetails ??
        DeliveryInstructionsStore.instance.get(widget.orderId);
    final effective = saved.hasAny ? saved : const DeliveryInstructions();
    final preview = effective.hasAny
        ? effective.summary
        : (legacy != null && legacy.isNotEmpty
              ? legacy
              : 'Add instructions for the delivery partner');

    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Container(
        key: const ValueKey('track_instructions_card'),
        padding: EdgeInsets.fromLTRB(
          context.rs(14),
          context.rs(12),
          context.rs(14),
          context.rs(12),
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: OxroColors.border),
          boxShadow: [
            BoxShadow(
              color: OxroColors.charcoal.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              key: const ValueKey('track_instructions_toggle'),
              onTap: locked
                  ? () => showOxroSnack(
                      context,
                      'Instructions are locked after pickup',
                    )
                  : _toggleInstructions,
              borderRadius: BorderRadius.circular(12),
              child: Row(
                children: [
                  Container(
                    width: context.rs(40),
                    height: context.rs(40),
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: OxroColors.instructionBluePale,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.location_on_outlined,
                      size: 20,
                      color: OxroColors.instructionBlue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add delivery instructions',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: context.font(15),
                            fontWeight: FontWeight.w900,
                            color: OxroColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Voice instructions and leave at door',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: context.font(11),
                            color: OxroColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (locked && effective.hasAny)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: OxroColors.pageBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Locked after pickup',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: OxroColors.muted,
                        ),
                      ),
                    ),
                  Icon(
                    _instructionsOpen
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: OxroColors.muted,
                  ),
                ],
              ),
            ),
            if (!_instructionsOpen)
              Padding(
                key: const ValueKey('track_instructions_preview'),
                padding: EdgeInsets.only(top: context.rs(8)),
                child: Text(
                  preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.font(11.5),
                    color: OxroColors.muted,
                  ),
                ),
              ),
            if (_instructionsOpen)
              Padding(
                padding: EdgeInsets.only(top: context.rs(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 420 ? 3 : 2;
                        return GridView.count(
                          crossAxisCount: cols,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: cols == 3 ? 0.92 : 1.02,
                          children: [
                            _diTile(
                              key: 'di_audio_tile',
                              icon: Icons.mic_none_rounded,
                              title: 'Record Audio',
                              subtitle: 'Tap to record',
                              selected: _draft.recordAudio,
                              onTap: locked ? null : _toggleRecording,
                            ),
                            _diTile(
                              key: 'di_door_tile',
                              icon: Icons.door_front_door_outlined,
                              title: 'Leave at Door',
                              subtitle: 'Leave near the door',
                              selected: _draft.leaveAtDoor,
                              onTap: locked
                                  ? null
                                  : () => _toggleInstruction('door'),
                            ),
                            _diTile(
                              key: 'di_guard_tile',
                              icon: Icons.shield_outlined,
                              title: 'Leave with Guard',
                              subtitle: 'Give it to security',
                              selected: _draft.leaveWithGuard,
                              onTap: locked
                                  ? null
                                  : () => _toggleInstruction('guard'),
                            ),
                            _diTile(
                              key: 'di_bell_tile',
                              icon: Icons.notifications_off_outlined,
                              title: "Don't Ring Bell",
                              subtitle: "Please don't ring",
                              selected: _draft.dontRingBell,
                              onTap: locked
                                  ? null
                                  : () => _toggleInstruction('bell'),
                            ),
                            _diTile(
                              key: 'di_custom_tile',
                              icon: Icons.edit_outlined,
                              title: 'Custom Instruction',
                              subtitle: 'Add your own note',
                              selected: _customTile,
                              onTap: locked
                                  ? null
                                  : () => _toggleInstruction('custom'),
                            ),
                          ],
                        );
                      },
                    ),
                    if (_audio.recording.value ||
                        _audio.localPath != null ||
                        _draft.audioUrl != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: _audioControls(),
                      ),
                    if (_customTile)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: KeyedSubtree(
                          key: const ValueKey('track_custom_instruction'),
                          child: TextField(
                            key: const ValueKey('di_custom_field'),
                            controller: _customInstructionController,
                            enabled: !locked,
                            maxLines: 2,
                            minLines: 1,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              hintText: 'e.g. Leave near the main gate',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: OxroColors.border,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_instructionError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _instructionError!,
                          key: const ValueKey('di_error'),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.red,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    KeyedSubtree(
                      key: const ValueKey('track_save_instruction'),
                      child: FilledButton(
                        key: const ValueKey('di_save'),
                        onPressed: locked || _savingInstructions
                            ? null
                            : _saveInstructions,
                        style: FilledButton.styleFrom(
                          backgroundColor: OxroColors.instructionBlue,
                          foregroundColor: Colors.white,
                          minimumSize: Size(double.infinity, context.rs(44)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _savingInstructions
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Save'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveInstructions() async {
    setState(() => _instructionError = null);
    if (_audio.recording.value) {
      setState(() => _instructionError = 'Stop the recording before saving');
      return;
    }
    final text = _customInstructionController.text.trim();
    if (_customTile && text.isEmpty) {
      setState(
        () => _instructionError =
            'Enter a custom instruction or deselect Custom Instruction',
      );
      return;
    }
    final hasAudio = _audio.localPath != null || _draft.audioUrl != null;
    final details = _draft.copyWith(
      customInstruction: _customTile ? text : null,
      recordAudio: hasAudio,
      audioDurationMs: hasAudio ? _audio.elapsedSeconds.value * 1000 : null,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    if (!details.hasAny) {
      setState(() => _instructionError = 'Select at least one instruction');
      return;
    }
    setState(() => _savingInstructions = true);
    Uint8List? bytes;
    if (_audio.localPath != null) {
      try {
        bytes = await _audio.readRecording();
      } on DeliveryAudioException catch (e) {
        if (!mounted) return;
        setState(() {
          _savingInstructions = false;
          _instructionError = e.message;
        });
        showOxroSnack(context, e.message);
        return;
      }
    }
    final ok = CustomerIdentity.networkEnabled
        ? await _repo.saveDeliveryInstructions(
            widget.orderId,
            details,
            audioBytes: bytes,
            audioDurationMs: details.audioDurationMs,
          )
        : (OrderRepo.debugSaveInstructionsResult ?? true);
    if (!mounted) return;
    setState(() => _savingInstructions = false);
    if (!ok) {
      setState(
        () => _instructionError = 'Could not save instructions. Please retry.',
      );
      showOxroSnack(context, 'Could not save instructions');
      return;
    }
    await DeliveryInstructionsStore.instance.apply(widget.orderId, details);
    if (_audio.localPath != null) await _audio.discardRecording();
    if (!mounted) return;
    setState(() {
      _live = LiveTracking(
        status:
            _live?.status ?? OrderStore.instance.statusOf(widget.orderId).name,
        estimatedArrivalMinutes: _live?.estimatedArrivalMinutes ?? 0,
        partnerName: _live?.partnerName,
        deliveryInstructions: details.summary,
        deliveryInstructionDetails: details,
      );
      _instructionsOpen = false;
    });
    showOxroSnack(context, 'Delivery instructions saved');
  }

  // ─── optional guarantee ────────────────────────────────────

  Widget _arrivalGuaranteeCard(LiveTracking live) {
    return Container(
      key: const ValueKey('track_guarantee_card'),
      padding: EdgeInsets.all(context.rs(14)),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F766E), Color(0xFF115E59)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.verified_user_rounded,
            color: Colors.white,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'On-Time Guarantee',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                  ),
                ),
                if (live.guaranteeText != null)
                  Text(
                    live.guaranteeText!,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── address / summary / restaurant / support ──────────────

  Widget _trackRow(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
    return Padding(
      key: key,
      padding: EdgeInsets.symmetric(vertical: context.rs(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: context.rs(22), color: iconColor),
          SizedBox(width: context.rs(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.font(13.5),
                    fontWeight: FontWeight.w800,
                    color: OxroColors.charcoal,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.font(11.5),
                    color: OxroColors.muted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  Widget _orderSummaryRow(
    BuildContext context, {
    required int payable,
    required int itemCount,
    required String firstItem,
    required String statusPill,
    required String? savings,
    required String paymentStatus,
  }) {
    final countLabel = itemCount == 1 ? 'item' : 'items';
    return _trackRow(
      context,
      icon: Icons.shopping_bag_outlined,
      iconColor: OxroColors.charcoal,
      title: 'Order summary',
      subtitle:
          '${Money.inr(payable)} | $itemCount $countLabel • Payment: $paymentStatus',
      trailing: GestureDetector(
        key: const ValueKey('track_view_order'),
        onTap: _openOrderDetails,
        behavior: HitTestBehavior.opaque,
        child: const Padding(
          padding: EdgeInsets.only(left: 8, bottom: 2),
          child: Text(
            'View ›',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: OxroColors.authBlue,
            ),
          ),
        ),
      ),
    );
  }

  Widget _restaurantCard(
    BuildContext context, {
    required OrderStatus status,
    required String? kitchenId,
    required String? kitchenName,
    required Restaurant? restaurant,
  }) {
    final canOpen = kitchenId != null && RestaurantRepo.byId(kitchenId) != null;
    final imageUrl = restaurant?.imageUrl;
    return PressScale(
      key: const ValueKey('track_restaurant_tap'),
      onTap: canOpen ? () => _openRestaurant(kitchenId) : () {},
      child: Container(
        key: const ValueKey('track_restaurant'),
        padding: EdgeInsets.all(context.rs(12)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: OxroColors.border),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: context.rs(64),
                height: context.rs(64),
                child: imageUrl != null
                    ? Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                OxroColors.royalBlue,
                                OxroColors.skyBlue,
                              ],
                            ),
                          ),
                        ),
                      )
                    : const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [OxroColors.royalBlue, OxroColors.skyBlue],
                          ),
                        ),
                      ),
              ),
            ),
            SizedBox(width: context.rs(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kitchenName ?? 'OXRO Restaurant',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.font(14),
                      fontWeight: FontWeight.w900,
                      color: OxroColors.charcoal,
                    ),
                  ),
                  SizedBox(height: context.rs(4)),
                  Text(
                    restaurant?.cuisineLabel ??
                        'Biryani • South Indian • Fast Food',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.font(11.5),
                      color: OxroColors.muted,
                    ),
                  ),
                  SizedBox(height: context.rs(8)),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.rs(10),
                      vertical: context.rs(5),
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF2FF),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _headline(status),
                      style: TextStyle(
                        fontSize: context.font(11),
                        fontWeight: FontWeight.w800,
                        color: _blue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: OxroColors.muted),
          ],
        ),
      ),
    );
  }

  Widget _helpSupportRow(BuildContext context) {
    final rows = [
      (Icons.report_gmailerrorred_outlined, 'Missing items in order'),
      (Icons.schedule_outlined, 'Delivery is delayed'),
      (Icons.support_agent_outlined, 'Contact support'),
    ];
    return Column(
      key: const ValueKey('track_help_support'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Need help with this order?',
          style: TextStyle(
            fontSize: context.font(13.5),
            fontWeight: FontWeight.w900,
            color: OxroColors.charcoal,
          ),
        ),
        const SizedBox(height: 8),
        for (final row in rows)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 2,
            ),
            leading: Icon(row.$1, color: OxroColors.royalBlue, size: 20),
            title: Text(
              row.$2,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: OxroColors.charcoal,
              ),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: OxroColors.muted,
            ),
            onTap: () => _openHelp(),
          ),
      ],
    );
  }

  Widget _savingsTile(String savings) {
    return Container(
      key: const ValueKey('track_savings'),
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.rs(10),
        vertical: context.rs(8),
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF8EF),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.savings_outlined, size: 16, color: OxroColors.green),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              savings,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF15803D),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── promo section (preserved) ────────────────────────────

  Widget _promoSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'OXRO Spotlight',
          style: TextStyle(
            fontSize: context.font(18),
            fontWeight: FontWeight.w900,
            color: OxroColors.charcoal,
            letterSpacing: -0.2,
          ),
        ),
        SizedBox(height: context.rs(12)),
        _PromoGrid(onOpen: _openPromo),
        SizedBox(height: context.rs(14)),
        _premiumCard(context),
        SizedBox(height: context.rs(14)),
        _adCard(context),
        SizedBox(height: context.rs(18)),
        Center(
          child: Text(
            'It happens\nonly with OXRO',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: context.font(30),
              height: 1.02,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.1,
              color: OxroColors.muted.withValues(alpha: 0.28),
            ),
          ),
        ),
      ],
    );
  }

  void _openPromo(int action) {
    switch (action) {
      case 0:
        pushScreen(context, const PremiumScreen());
        break;
      case 1:
        pushScreen(context, SubCategoryScreen(category: homeCategories[0]));
        break;
      case 2:
        pushScreen(context, SubCategoryScreen(category: homeCategories[4]));
        break;
      default:
        pushScreen(context, const PremiumScreen());
    }
  }

  int _unseenMsgCount(BuildContext context) {
    if (!CustomerIdentity.networkEnabled) return 1;
    return _messages
        .where((m) => (m['senderRole'] ?? '').toString() == 'partner')
        .length;
  }

  /// Partner message notification card — sits between header and map.
  Widget _messageCard(BuildContext context) {
    final n = _unseenMsgCount(context);
    if (n == 0) return const SizedBox.shrink();
    return PressScale(
      key: const ValueKey('track_message_tap'),
      onTap: _openChat,
      child: Container(
        key: const ValueKey('track_message_card'),
        margin: EdgeInsets.symmetric(horizontal: context.padX),
        padding: EdgeInsets.symmetric(
          horizontal: context.rs(14),
          vertical: context.rs(12),
        ),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF2FF),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: context.rs(40),
              height: context.rs(40),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.schedule_rounded, size: 22, color: _blue),
            ),
            SizedBox(width: context.rs(10)),
            Expanded(
              child: Text(
                'You have $n new message${n == 1 ? '' : 's'} from the delivery partner',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.font(12.5),
                  fontWeight: FontWeight.w800,
                  color: OxroColors.charcoal,
                ),
              ),
            ),
            SizedBox(width: context.rs(8)),
            Text(
              'CHAT NOW',
              style: TextStyle(
                fontSize: context.font(11),
                fontWeight: FontWeight.w900,
                color: _blue,
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 18, color: _blue),
          ],
        ),
      ),
    );
  }

  Widget _premiumCard(BuildContext context) {
    return ListenableBuilder(
      listenable: PremiumStore.instance,
      builder: (context, _) {
        final member = PremiumStore.instance.isMember;
        return Container(
          key: const ValueKey('track_premium_card'),
          padding: EdgeInsets.all(context.rs(16)),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [OxroColors.premiumDeep, OxroColors.premiumWine],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: OxroColors.premiumChampagne.withValues(alpha: 0.38),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.workspace_premium_rounded,
                size: 22,
                color: OxroColors.premiumChampagne,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  member
                      ? 'OXRO PREMIUM member'
                      : 'Unlock FREE delivery with OXRO PREMIUM',
                  style: TextStyle(
                    fontSize: context.font(13),
                    fontWeight: FontWeight.w800,
                    color: OxroColors.premiumCream,
                  ),
                ),
              ),
              PressScale(
                key: const ValueKey('track_premium_cta'),
                onTap: () => pushScreen(context, const PremiumScreen()),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.rs(12),
                    vertical: context.rs(8),
                  ),
                  decoration: BoxDecoration(
                    color: OxroColors.premiumCream,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    member ? 'Manage' : 'Join',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: OxroColors.premiumInk,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _adCard(BuildContext context) {
    return PressScale(
      key: const ValueKey('track_ad'),
      onTap: () =>
          pushScreen(context, SubCategoryScreen(category: homeCategories[0])),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: OxroColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            SizedBox(
              width: context.rs(112),
              height: context.rs(96),
              child: Image.asset(
                FoodMedia.heroBbq,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [OxroColors.royalBlue, OxroColors.skyBlue],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.all(context.rs(12)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Weekend biryani festival',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.font(13.5),
                        fontWeight: FontWeight.w900,
                        color: OxroColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Fresh dum specials, hot to your door',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: OxroColors.muted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PromoGrid extends StatelessWidget {
  const _PromoGrid({required this.onOpen});

  final void Function(int action) onOpen;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _PromoTile(
            key: const ValueKey('track_promo_0'),
            label: 'FREE DELIVERY',
            sub: 'with OXRO PREMIUM',
            accent: OxroColors.royalBlue,
            onTap: () => onOpen(0),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _PromoTile(
            key: const ValueKey('track_promo_1'),
            label: 'BIRYANI FEST',
            sub: 'Flat 30% off',
            accent: const Color(0xFFB3261E),
            onTap: () => onOpen(1),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _PromoTile(
            key: const ValueKey('track_promo_2'),
            label: 'PIZZA CLUB',
            sub: 'Buy 1 get 1',
            accent: const Color(0xFF0A8CFF),
            onTap: () => onOpen(2),
          ),
        ),
      ],
    );
  }
}

class _PromoTile extends StatelessWidget {
  const _PromoTile({
    super.key,
    required this.label,
    required this.sub,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final String sub;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [accent, accent.withValues(alpha: 0.75)],
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              style: const TextStyle(fontSize: 10, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('track_divider'),
      height: 1,
      color: OxroColors.border,
      margin: const EdgeInsets.symmetric(vertical: 4),
    );
  }
}
