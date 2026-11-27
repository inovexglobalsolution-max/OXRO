import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
import 'package:oxro/app/widgets/adjusted_rating.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/app/widgets/press_scale.dart';
import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/categories/presentation/screens/sub_category_screen.dart';
import 'package:oxro/features/help/presentation/screens/help_screen.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/offers/presentation/screens/offers_screen.dart';
import 'package:oxro/features/orders/data/delivery_audio_service.dart';
import 'package:oxro/features/orders/data/delivery_instructions.dart';
import 'package:oxro/features/orders/data/delivery_instructions_store.dart';
import 'package:oxro/features/orders/data/order_pricing.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/screens/order_chat_screen.dart';
import 'package:oxro/features/orders/presentation/screens/order_details_screen.dart';
import 'package:oxro/features/orders/presentation/screens/rate_delivery_partner_screen.dart';
import 'package:oxro/features/orders/presentation/screens/rate_restaurant_screen.dart';
import 'package:oxro/features/premium/presentation/screens/premium_screen.dart';
import 'package:oxro/features/restaurants/data/restaurant.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';
import 'package:oxro/features/restaurants/presentation/screens/restaurant_screen.dart';

const _blue = Color(0xFF1769FF);
const _blueDeep = Color(0xFF0D47C9);

const _diNavy = Color(0xFF0A2472);
const _diTint = Color(0xFFEDF1FB);
const _diOrange = Color(0xFFFF5A1F);
const _diRed = Color(0xFFDC2626);
const _diGreen = Color(0xFF10B981);
const _diInk = Color(0xFF1B1B20);
const _diMuted = Color(0xFF5C5E69);
const _diOutline = Color(0xFFE5E2DC);
const _diSuggestions = ['2nd floor', 'Near main gate', 'Leave at reception'];

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key, required this.orderId});

  final String orderId;

  /// Test seam — replaces the network+realtime flow with a fixed payload
  /// so widget tests stay deterministic offline.
  @visibleForTesting
  static LiveTracking? debugTrackingOverride;

  /// Temporary QA seam: renders this screen as delivered so the rating
  /// entry points can be reviewed before the real delivery flow exists.
  static bool debugForceDeliveredStatus = false;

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
  bool _instructionsSaved = false;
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

  void _openRestaurantChat(String? kitchenName, Restaurant? restaurant) {
    final name = kitchenName ?? restaurant?.name;
    pushScreen(
      context,
      OrderChatScreen(orderId: widget.orderId, partnerName: name),
    );
  }

  Future<void> _callRestaurant(String phone) async {
    final p = phone.trim().isEmpty ? '+919876543210' : phone.trim();
    final normalized = p.startsWith('+') ? p : '+91$p';
    final uri = Uri.parse('tel:$normalized');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
      return;
    }
    if (!mounted) return;
    showOxroSnack(context, 'Could not place the call');
  }

  void _openOrderDetails() {
    pushScreen(context, OrderDetailsScreen(orderId: widget.orderId));
  }

  Widget _rateBanner(
    BuildContext context, {
    required String? kitchenId,
    required String? kitchenName,
    required Restaurant? restaurant,
  }) {
    return Container(
      key: const ValueKey('track_rate_banner'),
      padding: EdgeInsets.all(context.rs(12)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: OxroColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Rate your order',
            style: TextStyle(
              fontSize: context.font(14),
              fontWeight: FontWeight.w900,
              color: OxroColors.charcoal,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Your feedback helps the partner and the kitchen.',
            style: TextStyle(fontSize: 12, color: OxroColors.muted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('track_rate_banner_partner'),
                onPressed: () => _ratePartner(_live),
                icon: const Icon(Icons.two_wheeler_rounded, size: 16),
                label: const Text('Rate delivery'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: OxroColors.primary,
                  side: const BorderSide(color: OxroColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('track_rate_banner_restaurant'),
                onPressed: () =>
                    _rateRestaurant(kitchenId, kitchenName, restaurant),
                icon: const Icon(Icons.restaurant_rounded, size: 16),
                label: const Text('Rate restaurant'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: OxroColors.primary,
                  side: const BorderSide(color: OxroColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _ratePartner(LiveTracking? live) {
    final order = OrderStore.instance.byId(widget.orderId);
    pushScreen(
      context,
      RateDeliveryPartnerScreen(
        orderId: widget.orderId,
        partnerId: live?.partnerId,
        partnerName: live?.partnerName,
        partnerPhotoUrl: live?.partnerPhotoUrl,
        partnerRating: live?.partnerRating,
        restaurantId: order?.restaurantId,
        restaurantName: order?.kitchenName,
      ),
    );
  }

  void _rateRestaurant(
    String? kitchenId,
    String? kitchenName,
    Restaurant? restaurant,
  ) {
    final order = OrderStore.instance.byId(widget.orderId);
    pushScreen(
      context,
      RateRestaurantScreen(
        orderId: widget.orderId,
        restaurantId: kitchenId ?? order?.restaurantId,
        restaurantName: kitchenName ?? restaurant?.name ?? order?.kitchenName,
        cuisines: restaurant?.cuisineLabel,
        imageUrl: restaurant?.imageUrl,
        products: order?.products ?? const [],
      ),
    );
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
    final status = TrackingScreen.debugForceDeliveredStatus
        ? OrderStatus.delivered
        : store.statusOf(widget.orderId);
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
                      if (status == OrderStatus.delivered) ...[
                        SizedBox(height: context.rs(12)),
                        _in(
                          0.02,
                          _rateBanner(
                            context,
                            kitchenId: kitchenId,
                            kitchenName: kitchenName,
                            restaurant: restaurant,
                          ),
                        ),
                      ],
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
                            child: AdjustedPartnerRating(
                              partnerId: live?.partnerId,
                              partnerName: partnerName,
                              base: live?.partnerRating ?? 4.8,
                              baseCount: live?.partnerCompletedDeliveries ?? 0,
                              builder: (rating) => Text(
                                ' ${rating.toStringAsFixed(1)} • ',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: OxroColors.charcoal,
                                ),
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
          if (status == OrderStatus.delivered) ...[
            const SizedBox(height: 10),
            GestureDetector(
              key: const ValueKey('track_rate_btn'),
              onTap: () => _ratePartner(live),
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: OxroColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.star_border_rounded,
                      size: 17,
                      color: OxroColors.primary,
                    ),
                    SizedBox(width: context.rs(8)),
                    const Expanded(
                      child: Text(
                        'Rate this delivery',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: OxroColors.primary,
                        ),
                      ),
                    ),
                    const Text(
                      '›',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: OxroColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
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
        _instructionsSaved = false;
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
      _instructionsSaved = false;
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
        case 'dog':
          _draft = _draft.copyWith(bewareOfDog: !_draft.bewareOfDog);
        case 'call':
          _draft = _draft.copyWith(avoidCalling: !_draft.avoidCalling);
        case 'arrival':
          _draft = _draft.copyWith(callOnArrival: !_draft.callOnArrival);
        case 'custom':
          _customTile = !_customTile;
          if (!_customTile) _customInstructionController.clear();
      }
    });
  }

  void _addNoteSuggestion(String value) {
    final current = _customInstructionController.text.trim();
    final next = current.isEmpty ? value : '$current, $value';
    _customInstructionController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    setState(() => _instructionsSaved = false);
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
    required String title,
    required bool selected,
    VoidCallback? onTap,
    IconData? icon,
    String? svgAsset,
    bool recording = false,
  }) {
    final color = recording
        ? _diRed
        : selected
        ? _diOrange
        : _diNavy;
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: PressScale(
        key: ValueKey(key),
        onTap: onTap,
        scale: 0.97,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.all(context.rs(10)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              width: 1.5,
              color: recording
                  ? _diRed
                  : selected
                  ? _diOrange
                  : _diNavy.withValues(alpha: 0.22),
            ),
            gradient: LinearGradient(
              begin: const Alignment(-.47, -1),
              end: const Alignment(.47, 1),
              colors: recording
                  ? const [Color(0xFFFFF5F5), Color(0xFFFFE4E6)]
                  : selected
                  ? const [Color(0xFFFFFDFB), Color(0xFFFFF2EC)]
                  : const [Color(0xFFF8FAFF), _diTint],
            ),
            boxShadow: recording
                ? const [
                    BoxShadow(
                      color: Color(0x29DC2626),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ]
                : selected
                ? const [
                    BoxShadow(
                      color: Color(0x24FF5A1F),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ]
                : const [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (svgAsset != null)
                    SvgPicture.asset(
                      svgAsset,
                      width: 22,
                      height: 22,
                      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                    )
                  else
                    Icon(icon, size: 22, color: color),
                  _diCheck(selected),
                ],
              ),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.font(12),
                  height: 16 / 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.1,
                  color: _diInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _diCheck(bool checked) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: checked ? _diOrange : Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: checked ? _diOrange : _diNavy.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: checked
          ? const Icon(Icons.check, size: 13, color: Colors.white)
          : null,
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
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.all(context.rs(10)),
          decoration: BoxDecoration(
            color: recording ? const Color(0xFFFFF5F5) : _diTint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: recording
                  ? _diRed.withValues(alpha: 0.45)
                  : _diNavy.withValues(alpha: 0.18),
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
                    color: recording ? _diRed : _diNavy,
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
                        color: recording ? _diRed : _diInk,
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
                        backgroundColor: _diRed,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.stop, size: 16),
                      label: const Text('Stop'),
                    )
                  else ...[
                    FilledButton.icon(
                      key: const ValueKey('di_play'),
                      onPressed: _audio.playing.value ? null : _playRecording,
                      style: FilledButton.styleFrom(
                        backgroundColor: _diNavy,
                        foregroundColor: Colors.white,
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
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _diOutline),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A0A2472),
              blurRadius: 28,
              offset: Offset(0, 10),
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
              borderRadius: BorderRadius.circular(16),
              child: Row(
                children: [
                  Container(
                    width: context.rs(40),
                    height: context.rs(40),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _diTint,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _diNavy.withValues(alpha: 0.15),
                      ),
                    ),
                    child: const Icon(
                      Icons.location_on_outlined,
                      size: 20,
                      color: _diNavy,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Add delivery instructions',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.font(15),
                        height: 20 / 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.15,
                        color: _diInk,
                      ),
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
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _instructionsOpen ? 0 : 0.5,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.keyboard_arrow_up,
                      size: 20,
                      color: _diMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (!_instructionsOpen)
              Padding(
                key: const ValueKey('track_instructions_preview'),
                padding: EdgeInsets.only(top: context.rs(8)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_instructionsSaved) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _diGreen.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Instructions saved ✓',
                          style: TextStyle(
                            fontSize: context.font(10),
                            fontWeight: FontWeight.w700,
                            color: _diGreen,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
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
                  ],
                ),
              ),
            if (_instructionsOpen)
              Padding(
                padding: EdgeInsets.only(top: context.rs(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListenableBuilder(
                      listenable: _audio.recording,
                      builder: (context, _) {
                        final tiles = <Widget>[
                          _diTile(
                            key: 'di_audio_tile',
                            icon: Icons.mic_none_rounded,
                            title: 'Record Audio',
                            selected: _draft.recordAudio,
                            recording: _audio.recording.value,
                            onTap: locked ? null : _toggleRecording,
                          ),
                          _diTile(
                            key: 'di_door_tile',
                            icon: Icons.door_front_door_outlined,
                            title: 'Leave at Door',
                            selected: _draft.leaveAtDoor,
                            onTap: locked
                                ? null
                                : () => _toggleInstruction('door'),
                          ),
                          _diTile(
                            key: 'di_guard_tile',
                            svgAsset: 'assets/icons/security_guard.svg',
                            title: 'Leave with Guard',
                            selected: _draft.leaveWithGuard,
                            onTap: locked
                                ? null
                                : () => _toggleInstruction('guard'),
                          ),
                          _diTile(
                            key: 'di_bell_tile',
                            icon: Icons.notifications_off_outlined,
                            title: "Don't Ring Bell",
                            selected: _draft.dontRingBell,
                            onTap: locked
                                ? null
                                : () => _toggleInstruction('bell'),
                          ),
                          _diTile(
                            key: 'di_dog_tile',
                            icon: Icons.pets_outlined,
                            title: 'Beware of Dog',
                            selected: _draft.bewareOfDog,
                            onTap: locked
                                ? null
                                : () => _toggleInstruction('dog'),
                          ),
                          _diTile(
                            key: 'di_call_tile',
                            icon: Icons.phone_disabled_outlined,
                            title: 'Avoid Calling',
                            selected: _draft.avoidCalling,
                            onTap: locked
                                ? null
                                : () => _toggleInstruction('call'),
                          ),
                          _diTile(
                            key: 'di_arrival_tile',
                            icon: Icons.phone_in_talk_outlined,
                            title: 'Call on Arrival',
                            selected: _draft.callOnArrival,
                            onTap: locked
                                ? null
                                : () => _toggleInstruction('arrival'),
                          ),
                          _diTile(
                            key: 'di_custom_tile',
                            icon: Icons.edit_outlined,
                            title: 'Custom Instruction',
                            selected: _customTile,
                            onTap: locked
                                ? null
                                : () => _toggleInstruction('custom'),
                          ),
                        ];
                        return SizedBox(
                          height: context.rs(112),
                          child: ScrollConfiguration(
                            behavior: ScrollConfiguration.of(
                              context,
                            ).copyWith(scrollbars: false),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.fromLTRB(2, 2, 2, 6),
                              child: Row(
                                children: [
                                  for (var i = 0; i < tiles.length; i++) ...[
                                    if (i > 0) const SizedBox(width: 10),
                                    SizedBox(
                                      width: context.rs(112),
                                      height: context.rs(104),
                                      child: tiles[i],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF5F3EF),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: _diOutline),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.edit_note,
                                      color: _diNavy,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        key: const ValueKey('di_custom_field'),
                                        controller:
                                            _customInstructionController,
                                        enabled: !locked,
                                        maxLines: 2,
                                        minLines: 1,
                                        textInputAction: TextInputAction.done,
                                        style: TextStyle(
                                          fontSize: context.font(12),
                                          fontWeight: FontWeight.w500,
                                          color: _diInk,
                                        ),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.zero,
                                          hintText:
                                              'Add landmark, gate code, or floor note...',
                                          hintStyle: TextStyle(
                                            fontSize: context.font(12),
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFF757682),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final s in _diSuggestions)
                                    PressScale(
                                      onTap: locked
                                          ? null
                                          : () => _addNoteSuggestion(s),
                                      scale: 0.97,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _diTint,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          '+ $s',
                                          style: TextStyle(
                                            fontSize: context.font(11),
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: -.1,
                                            color: _diNavy,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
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
                      child: PressScale(
                        key: const ValueKey('di_save'),
                        scale: 0.98,
                        onTap: locked || _savingInstructions
                            ? null
                            : _saveInstructions,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: context.rs(44),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _instructionsSaved
                                ? _diGreen
                                : locked
                                ? _diNavy.withValues(alpha: 0.45)
                                : _diNavy,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x380A2472),
                                blurRadius: 16,
                                offset: Offset(0, 6),
                              ),
                            ],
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
                              : Text(
                                  _instructionsSaved
                                      ? 'Instructions Saved ✓'
                                      : 'Save Instructions',
                                  style: TextStyle(
                                    fontSize: context.font(14),
                                    height: 20 / 14,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -.15,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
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
      _instructionsSaved = true;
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
            if (status == OrderStatus.delivered)
              GestureDetector(
                key: const ValueKey('track_rate_restaurant'),
                onTap: () =>
                    _rateRestaurant(kitchenId, kitchenName, restaurant),
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.star_border_rounded,
                    size: 20,
                    color: OxroColors.primary,
                  ),
                ),
              ),
            IconButton(
              key: const ValueKey('track_restaurant_call'),
              tooltip: 'Call restaurant',
              onPressed: () => _callRestaurant(restaurant?.phone ?? ''),
              icon: const Icon(
                Icons.call_rounded,
                color: OxroColors.green,
                size: 20,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            ),
            IconButton(
              key: const ValueKey('track_restaurant_chat'),
              tooltip: 'Chat with restaurant',
              onPressed: () => _openRestaurantChat(kitchenName, restaurant),
              icon: const Icon(
                Icons.chat_bubble_outline_rounded,
                color: OxroColors.authBlue,
                size: 20,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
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
        Row(
          children: [
            Expanded(
              child: Text(
                'OXRO Spotlight',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.font(18),
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF131720),
                  letterSpacing: -0.4,
                ),
              ),
            ),
            SizedBox(width: context.rs(6)),
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: Color(0xFFFF4B6E),
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: context.rs(8)),
            Flexible(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.rs(10),
                  vertical: context.rs(5),
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7E6),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFFDF99)),
                ),
                child: Text(
                  'SPECIAL ADS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFFD48207),
                    fontSize: context.font(11),
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: context.rs(14)),
        _PromoGrid(onOpen: _openPromo),
        SizedBox(height: context.rs(16)),
        _blitzBanner(context),
        SizedBox(height: context.rs(14)),
        _chefCard(context),
        SizedBox(height: context.rs(18)),
        Text(
          'It happens',
          style: TextStyle(
            fontSize: context.font(22),
            height: 1.05,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: const Color(0xFFCBD5E1).withValues(alpha: 1),
          ),
        ),
        Text(
          'only with OXRO',
          style: TextStyle(
            fontSize: context.font(26),
            height: 1.05,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
            color: const Color(0xFFCBD5E1).withValues(alpha: 1),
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

  Widget _adChip(BuildContext context, String label, {required bool gold}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: gold
            ? Colors.black.withValues(alpha: 0.25)
            : Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: gold ? const Color(0xFFFFD166) : Colors.white,
          fontSize: context.font(9),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _blitzBanner(BuildContext context) {
    return PressScale(
      key: const ValueKey('track_blitz_banner'),
      onTap: () => pushScreen(context, const OffersScreen()),
      child: Container(
        padding: EdgeInsets.all(context.rs(16)),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFD64535), Color(0xFF4A101E)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFD64535).withValues(alpha: 0.25),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: context.rs(44),
              height: context.rs(44),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFFFDF00), Color(0xFFFF9E00)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.bolt_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
            SizedBox(width: context.rs(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: context.rs(6),
                    runSpacing: context.rs(4),
                    children: [
                      _adChip(context, 'WEEKEND BLITZ', gold: true),
                      _adChip(context, 'CODE: FEAST50', gold: false),
                    ],
                  ),
                  SizedBox(height: context.rs(6)),
                  Text(
                    'Flat 50% OFF on Top Gourmet',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: context.font(14.5),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '+ Free Dessert above ₹299',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: context.font(11),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: context.rs(8)),
            Container(
              key: const ValueKey('track_blitz_claim'),
              padding: EdgeInsets.symmetric(
                horizontal: context.rs(14),
                vertical: context.rs(9),
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Text(
                'Claim',
                style: TextStyle(
                  color: const Color(0xFF380B15),
                  fontSize: context.font(13.5),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chefCard(BuildContext context) {
    return PressScale(
      key: const ValueKey('track_chef_card'),
      onTap: () => _openRestaurant('r_burger_king'),
      child: Container(
        padding: EdgeInsets.all(context.rs(14)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  Image.asset(
                    FoodMedia.burgerFries,
                    width: context.rs(104),
                    height: context.rs(104),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: context.rs(104),
                      height: context.rs(104),
                      color: const Color(0xFF20232A),
                      child: const Icon(Icons.fastfood, color: Colors.orange),
                    ),
                  ),
                  Positioned(
                    bottom: context.rs(6),
                    left: context.rs(6),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: context.rs(104) - context.rs(14),
                      ),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: context.rs(4),
                          vertical: context.rs(2),
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'FLAT 40% OFF',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: const Color(0xFFFFD166),
                            fontSize: context.font(7.5),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: context.rs(14)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "★ CHEF'S SPOTLIGHT",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFFD97706),
                      fontSize: context.font(10.5),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                  SizedBox(height: context.rs(4)),
                  Text(
                    'Gourmet Burger Carnival',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.font(15),
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF191D23),
                    ),
                  ),
                  SizedBox(height: context.rs(3)),
                  Text(
                    'Craft brioche burgers, loaded fries & secret dip',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.font(12),
                      color: OxroColors.muted,
                      height: 1.25,
                    ),
                  ),
                  SizedBox(height: context.rs(10)),
                  Text(
                    'Free delivery included',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFF16A34A),
                      fontSize: context.font(11.5),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: context.rs(8)),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      key: const ValueKey('track_chef_order'),
                      padding: EdgeInsets.symmetric(
                        horizontal: context.rs(10),
                        vertical: context.rs(5),
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF5FF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        'Order ›',
                        style: TextStyle(
                          color: const Color(0xFF1E5BEE),
                          fontSize: context.font(12),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

  static const _tags = ['VIP PERK', 'FESTIVAL', 'WEEKLY'];
  static const _titles = ['FREE\nDELIVERY', 'BIRYANI\nFEST', 'PIZZA\nCLUB'];
  static const _subtitles = ['with OXRO PREMIUM', null, null];
  static const _pills = [null, 'Flat 30% off', 'Buy 1 get 1'];
  static const _gradients = [
    [Color(0xFF243B55), Color(0xFF141E30)],
    [Color(0xFFC04848), Color(0xFF9E3838)],
    [Color(0xFF1E88E5), Color(0xFF1565C0)],
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: context.rs(144),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: context.padX),
        itemCount: _tags.length,
        separatorBuilder: (_, _) => SizedBox(width: context.rs(12)),
        itemBuilder: (context, i) => _PromoTile(
          key: ValueKey('track_promo_$i'),
          tag: _tags[i],
          trailingTagIcon: i == 1 ? '🔥' : null,
          title: _titles[i],
          subtitle: _subtitles[i],
          pillText: _pills[i],
          gradient: LinearGradient(colors: _gradients[i]),
          onTap: () => onOpen(i),
        ),
      ),
    );
  }
}

class _PromoTile extends StatelessWidget {
  const _PromoTile({
    super.key,
    required this.tag,
    required this.title,
    required this.gradient,
    required this.onTap,
    this.trailingTagIcon,
    this.subtitle,
    this.pillText,
  });

  final String tag;
  final String title;
  final Gradient gradient;
  final VoidCallback onTap;
  final String? trailingTagIcon;
  final String? subtitle;
  final String? pillText;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        width: context.rs(130),
        padding: EdgeInsets.all(context.rs(13)),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.rs(7),
                      vertical: context.rs(3),
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      tag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: const Color(0xFFFFD166),
                        fontSize: context.font(9.5),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
                if (trailingTagIcon != null)
                  Text(
                    trailingTagIcon!,
                    style: TextStyle(fontSize: context.font(12)),
                  ),
              ],
            ),
            Text(
              title,
              style: TextStyle(
                color: Colors.white,
                fontSize: context.font(14.5),
                fontWeight: FontWeight.w900,
                height: 1.15,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: context.font(9.5),
                  fontWeight: FontWeight.w500,
                ),
              ),
            if (pillText != null)
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.rs(7),
                  vertical: context.rs(3),
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  pillText!,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: context.font(10),
                    fontWeight: FontWeight.w700,
                  ),
                ),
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
