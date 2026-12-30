import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/detail/data/product_sizes.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/bill_summary.dart';
import 'package:oxro/features/orders/data/order_pricing.dart';
import 'package:oxro/features/restaurants/data/restaurant.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';
import 'package:oxro/app/repositories/order_repo.dart';
import 'package:oxro/app/api/customer_identity.dart';

/// Order status buckets: active vs past.
enum OrderStatus { processing, shipped, outForDelivery, delivered, cancelled }

extension OrderStatusLabel on OrderStatus {
  String get label => switch (this) {
    OrderStatus.processing => 'Order confirmed',
    OrderStatus.shipped => 'Preparing',
    OrderStatus.outForDelivery => 'On the way',
    OrderStatus.delivered => 'Delivered',
    OrderStatus.cancelled => 'Cancelled',
  };
}

/// Delivered + cancelled live in the Past column.

bool isPast(OrderStatus s) =>
    s == OrderStatus.delivered || s == OrderStatus.cancelled;

/// Mock order snapshot for 19 My Orders + 18 Tracking.
class MockOrder {
  const MockOrder({
    required this.id,
    required this.date,
    required this.status,
    required this.products,
    this.restaurantId,
    this.restaurantName,
    this.instructions,
    this.cutleryOptIn,
    this.deliveredAt,
    this.placedAt,
    this.bill,
    this.billSummary,
    this.paymentStatus,
    this.paymentMethod,
    this.deliveryAddressSnapshot,
  });

  final String id;

  /// Display string (UI + tracking).
  final String date;
  final OrderStatus status;
  final List<Product> products;

  /// Kitchen this order was placed with (null on legacy orders).
  final String? restaurantId;
  final String? restaurantName;

  /// Kitchen note captured at checkout (null when none).
  final String? instructions;

  /// Cutlery choice captured at checkout (null on legacy/seeded orders).
  final bool? cutleryOptIn;

  String? get kitchenName {
    if (restaurantName != null && restaurantName!.isNotEmpty) {
      return restaurantName;
    }
    if (products.isEmpty) return null;
    final name = products.first.restaurantName;
    return name == null || name.isEmpty ? null : name;
  }

  /// Real delivery timestamp; null = not delivered yet.
  /// Drives the 48-hr review window (ReviewRepo.canReview).
  final DateTime? deliveredAt;

  /// Machine-readable placement time used by the 7-day history filter.
  final DateTime? placedAt;

  DateTime get placedAtOrNow => placedAt ?? deliveredAt ?? DateTime.now();

  /// Frozen bill snapshot; null on legacy/seeded orders.
  final OrderBill? bill;

  /// Server-calculated bill summary; null on legacy/seeded orders.
  final BillSummary? billSummary;

  /// Payment state from the server ('paid' | 'pending'); null on mocks.
  final String? paymentStatus;
  final String? paymentMethod;
  final Map<String, dynamic>? deliveryAddressSnapshot;

  int get total => products.fold(0, (s, p) => s + p.price);

  /// Amount charged to the customer in paise (bill snapshot when present).
  int get payablePaise =>
      billSummary?.finalAmountPayablePaise ??
      bill?.grandTotalPaise ??
      total * 100;
}

/// One tracking step (done/current/pending derived by index).
class TrackingStep {
  const TrackingStep({
    required this.label,
    required this.time,
    required this.icon,
  });

  final String label;
  final String time;
  final IconData icon;
}

MockOrder? _orderFromMap(Map<String, dynamic> m) {
  final products = [
    for (final v in (m['products'] is List ? m['products'] as List : const []))
      if (v is Map) Product.fromJson(Map<String, dynamic>.from(v)),
  ];
  if (products.isEmpty) return null;

  final statusName = m['status'] as String?;
  final status = OrderStatus.values.cast<OrderStatus?>().firstWhere(
    (s) => s?.name == statusName,
    orElse: () => null,
  );
  if (status == null) return null;

  DateTime? deliveredAt;
  final delivered = m['deliveredAt'] ?? m['delivered_at'];
  if (delivered is String) deliveredAt = DateTime.tryParse(delivered);

  DateTime? placedAt;
  final placed =
      m['placedAt'] ?? m['placed_at'] ?? m['createdAt'] ?? m['created_at'];
  if (placed is String) placedAt = DateTime.tryParse(placed);

  final bill = m['bill'];
  return MockOrder(
    id: (m['id'] as String?) ?? '',
    date: (m['date'] as String?) ?? 'Today',
    status: status,
    products: List<Product>.unmodifiable(products),
    restaurantId:
        (m['restaurantId'] as String?) ?? m['restaurant_id'] as String?,
    restaurantName:
        (m['restaurantName'] as String?) ?? m['restaurant_name'] as String?,
    instructions: m['instructions'] as String?,
    cutleryOptIn: (m['cutleryOptIn'] as bool?) ?? m['cutlery_opt_in'] as bool?,
    deliveredAt: deliveredAt,
    placedAt: placedAt,
    bill: bill is Map
        ? OrderBill.fromJson(Map<String, dynamic>.from(bill))
        : null,
    billSummary: m['billSummary'] is Map
        ? BillSummary.fromJson(
            Map<String, dynamic>.from(m['billSummary'] as Map),
          )
        : null,
    paymentStatus:
        (m['paymentStatus'] as String?) ?? m['payment_status'] as String?,
    paymentMethod:
        (m['paymentMethod'] as String?) ?? m['payment_method'] as String?,
    deliveryAddressSnapshot:
        (m['deliveryAddressSnapshot'] ?? m['delivery_address_snapshot']) is Map
        ? Map<String, dynamic>.from(
            (m['deliveryAddressSnapshot'] ?? m['delivery_address_snapshot'])
                as Map,
          )
        : null,
  );
}

/// App-wide orders (mock, in-memory).
/// Checkout place appends here later; seeded with ref-like history.
class OrderStore extends ChangeNotifier {
  OrderStore._() {
    _seed();
  }

  /// Global instance (tests call [resetForTests] in setUp).
  static final OrderStore instance = OrderStore._();

  static const _kCache = 'oxro_orders_v2';

  Future<void>? _refreshInFlight;

  @visibleForTesting
  static void resetForTests() {
    instance._orders.clear();
    instance._seed();
    instance.notifyListeners();
  }

  /// Loads persisted orders incl. user-placed ones (call at splash).
  /// Server wins when reachable; SharedPreferences/seeded history is the
  /// offline fallback.
  Future<void> load() async {
    if (CustomerIdentity.networkEnabled) {
      try {
        final remote = await OrderRepo().fetchOrders();
        if (remote != null) {
          final remoteOrders = [
            for (final e in remote)
              if (e is Map) _orderFromMap(Map<String, dynamic>.from(e)),
          ];
          final merged = mergedWithSeedPast(
            remoteOrders.whereType<MockOrder>().toList(),
          );
          _orders
            ..clear()
            ..addAll(merged);
          await _persist();
          notifyListeners();
          return;
        }
      } catch (_) {
        // Offline — use the local cache below.
      }
    }
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kCache);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw) as List;
      final out = <MockOrder>[];
      for (final e in list) {
        if (e is! Map) continue;
        final order = _orderFromMap(Map<String, dynamic>.from(e));
        if (order != null) out.add(order);
      }
      if (out.isNotEmpty) {
        _orders
          ..clear()
          ..addAll(out);
        notifyListeners();
      }
    } catch (_) {
      // Best-effort cache only.
    }
  }

  /// Pull-to-refresh: refetches orders from the backend without
  /// touching the current list until fresh data arrives. On any
  /// failure the previously loaded orders stay exactly as they are.
  /// Overlapping pulls share one in-flight request.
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
      final remote = await OrderRepo().fetchOrders();
      if (remote == null) return;
      final remoteOrders = [
        for (final e in remote)
          if (e is Map) _orderFromMap(Map<String, dynamic>.from(e)),
      ];
      final merged = mergedWithSeedPast(
        remoteOrders.whereType<MockOrder>().toList(),
      );
      if (merged.isEmpty && _orders.isNotEmpty) return;
      _orders
        ..clear()
        ..addAll(merged);
      await _persist();
      notifyListeners();
    } catch (_) {
      // Offline — keep the orders already on screen.
    }
  }

  Future<void> _persist() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
        _kCache,
        jsonEncode([
          for (final o in _orders)
            {
              'id': o.id,
              'date': o.date,
              'status': o.status.name,
              if (o.restaurantId != null) 'restaurantId': o.restaurantId,
              if (o.restaurantName != null) 'restaurantName': o.restaurantName,
              if (o.instructions != null) 'instructions': o.instructions,
              if (o.cutleryOptIn != null) 'cutleryOptIn': o.cutleryOptIn,
              'products': [for (final pr in o.products) pr.toJson()],
              'deliveredAt': o.deliveredAt?.toIso8601String(),
              'placedAt': o.placedAtOrNow.toIso8601String(),
              if (o.bill != null) 'bill': o.bill!.toJson(),
              if (o.billSummary != null) 'billSummary': o.billSummary!.toJson(),
              if (o.paymentStatus != null) 'paymentStatus': o.paymentStatus,
              if (o.paymentMethod != null) 'paymentMethod': o.paymentMethod,
              if (o.deliveryAddressSnapshot != null)
                'deliveryAddressSnapshot': o.deliveryAddressSnapshot,
            },
        ]),
      );
    } catch (_) {
      // Best-effort cache only.
    }
  }

  void _changed() {
    notifyListeners();
    _persist();
  }

  /// Tests only: prepend a custom order (e.g. delivered for reviews).
  @visibleForTesting
  void injectForTests(MockOrder o) {
    _orders.insert(0, o);
    notifyListeners();
  }

  final List<MockOrder> _orders = [];

  static Product _dishAt(Restaurant restaurant, int index) {
    final dishes = restaurant.dishes.toList();
    return dishes[index % dishes.length];
  }

  static OrderBill _seedBill(List<Product> items) {
    final subtotal = items.fold(0, (s, p) => s + p.price) * 100;
    const packaging = 2000;
    final delivery = subtotal >= 49900 ? 0 : 3000;
    const platform = 500;
    final tax = 0; // GST included in dish prices
    return OrderBill(
      itemSubtotalPaise: subtotal,
      packagingPaise: packaging,
      deliveryPaise: delivery,
      platformFeePaise: platform,
      taxPaise: tax,
      tipPaise: 0,
      discountPaise: 0,
      grandTotalPaise: subtotal + packaging + delivery + platform + tax,
      configVersion: 1,
    );
  }

  List<MockOrder> _seedDemoOrders() {
    final now = DateTime.now();
    final paradise = RestaurantRepo.byId('r_paradise')!;
    final saravana = RestaurantRepo.byId('r_saravana')!;
    final dominos = RestaurantRepo.byId('r_dominos')!;
    final bbq = RestaurantRepo.byId('r_bbq')!;

    final paradiseItems = [_dishAt(paradise, 0), _dishAt(paradise, 1)];
    final saravanaDosa = _dishAt(saravana, 0);
    final saravanaIdli = _dishAt(saravana, 2);
    final dominosItems = [_dishAt(dominos, 0), _dishAt(dominos, 1)];
    final bbqItems = [_dishAt(bbq, 0), _dishAt(bbq, 1)];

    return [
      MockOrder(
        id: 'OXRO123457',
        date: '12 Aug',
        status: OrderStatus.shipped,
        placedAt: now.subtract(const Duration(days: 2)),
        products: paradiseItems,
        restaurantId: paradise.id,
        restaurantName: paradise.name,
        bill: _seedBill(paradiseItems),
      ),
      MockOrder(
        id: 'OXRO123458',
        date: '13 Aug',
        status: OrderStatus.processing,
        placedAt: now.subtract(const Duration(days: 1)),
        products: [saravanaDosa],
        restaurantId: saravana.id,
        restaurantName: saravana.name,
        bill: _seedBill([saravanaDosa]),
      ),
      MockOrder(
        id: 'OXRO123456',
        date: 'Today',
        status: OrderStatus.delivered,
        placedAt: now.subtract(const Duration(hours: 11)),
        products: dominosItems,
        restaurantId: dominos.id,
        restaurantName: dominos.name,
        deliveredAt: now.subtract(const Duration(hours: 10)),
        bill: _seedBill(dominosItems),
      ),
      MockOrder(
        id: 'OXRO123455',
        date: '3 days ago',
        status: OrderStatus.delivered,
        placedAt: now.subtract(const Duration(days: 3)),
        products: [saravanaIdli],
        restaurantId: saravana.id,
        restaurantName: saravana.name,
        deliveredAt: now.subtract(const Duration(days: 3)),
        bill: _seedBill([saravanaIdli]),
      ),
      MockOrder(
        id: 'OXRO123454',
        date: '6 days ago',
        status: OrderStatus.delivered,
        placedAt: now.subtract(const Duration(days: 6)),
        products: bbqItems,
        restaurantId: bbq.id,
        restaurantName: bbq.name,
        deliveredAt: now.subtract(const Duration(days: 6)),
        bill: _seedBill(bbqItems),
      ),
    ];
  }

  void _seed() => _orders.addAll(_seedDemoOrders());

  /// Server orders win on id match; seeded past history is appended so the
  /// demo orders stay visible even when a real backend has no past orders.
  @visibleForTesting
  static List<MockOrder> mergedWithSeedPast(List<MockOrder> remote) {
    final ids = remote.map((o) => o.id).toSet();
    final seeded = instance._seedDemoOrders().where(
      (o) => isPast(o.status) && !ids.contains(o.id),
    );
    return [...remote, ...seeded];
  }

  List<MockOrder> get active =>
      List.unmodifiable(_orders.where((o) => !isPast(o.status)));

  List<MockOrder> get past =>
      List.unmodifiable(_orders.where((o) => isPast(o.status)));

  /// Past orders placed within the last 7 days (My Orders history feed).
  List<MockOrder> get pastWithin7Days {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return List.unmodifiable(
      _orders.where(
        (o) => isPast(o.status) && !o.placedAtOrNow.isBefore(cutoff),
      ),
    );
  }

  List<MockOrder> get all => List.unmodifiable(_orders);

  MockOrder? byId(String id) {
    for (final o in _orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  /// Reorder: puts all past-order items back into the bag.
  /// Returns units added.
  int reorder(String id) {
    final o = byId(id);
    if (o == null) return 0;
    final kitchen = o.restaurantId;
    if (kitchen != null &&
        kitchen.isNotEmpty &&
        CartStore.instance.restaurantId != kitchen) {
      CartStore.instance.clear();
    }
    var n = 0;
    for (final p in o.products) {
      CartStore.instance.add(p, size: defaultSizeFor(p));
      n++;
    }
    return n;
  }

  /// Applies an order returned/read by the backend. If an order with the
  /// same id exists, it is replaced. Returns false when it cannot be decoded.
  bool applyServerOrder(Map<String, dynamic> raw) {
    final order = _orderFromMap(raw);
    if (order == null || order.id.isEmpty) return false;
    _orders.removeWhere((o) => o.id == order.id);
    _orders.insert(0, order);
    _changed();
    return true;
  }

  /// Persists a just-placed order snapshot (qty-expanded products).
  /// Prepends so it tops the Active column. Returns the id.
  /// [deliveredAt] stays null until delivery (drives review window).
  String placeOrder({
    required String id,
    required List<Product> products,
    String? restaurantId,
    String? restaurantName,
    String? instructions,
    bool? cutleryOptIn,
    String date = 'Today',
    DateTime? deliveredAt,
    OrderBill? bill,
    BillSummary? billSummary,
    String? paymentMethod,
    Map<String, dynamic>? deliveryAddressSnapshot,
  }) {
    _orders.insert(
      0,
      MockOrder(
        id: id,
        date: date,
        status: OrderStatus.processing,
        products: List<Product>.unmodifiable(products),
        restaurantId: restaurantId,
        restaurantName: restaurantName,
        instructions: instructions,
        cutleryOptIn: cutleryOptIn,
        deliveredAt: deliveredAt,
        bill: bill,
        billSummary: billSummary,
        paymentMethod: paymentMethod,
        deliveryAddressSnapshot: deliveryAddressSnapshot,
      ),
    );
    _changed();
    return id;
  }

  /// Status for an id; unknown ids fall back to shipped mock.
  OrderStatus statusOf(String id) {
    return byId(id)?.status ?? OrderStatus.shipped;
  }

  /// 5 tracking steps with mock times per status.
  /// Index < doneCount → done; == doneCount → current (unless
  /// delivered: all done).
  List<TrackingStep> trackingSteps(String id) {
    final st = statusOf(id);
    final date = byId(id)?.date ?? 'Today';
    const times = ['10:30 AM', '10:36 AM', '10:42 AM', '10:55 AM', '11:10 AM'];
    const labels = [
      'Order Placed',
      'Restaurant accepted',
      'Being prepared',
      'On the way',
      'Delivered',
    ];
    const icons = [
      Icons.receipt_outlined,
      Icons.storefront_outlined,
      Icons.restaurant_outlined,
      Icons.delivery_dining,
      Icons.home_outlined,
    ];
    return [
      for (var i = 0; i < 5; i++)
        TrackingStep(
          label: labels[i],
          time: i == 0
              ? '$date, ${times[i]}'
              : (i < _doneCount(st)
                    ? '$date, ${times[i]}'
                    : (i == _doneCount(st) &&
                              st != OrderStatus.delivered &&
                              st != OrderStatus.cancelled
                          ? 'now'
                          : (st == OrderStatus.delivered
                                ? '$date, 11:10 AM'
                                : '—'))),
          icon: icons[i],
        ),
    ];
  }

  static int _doneCount(OrderStatus s) {
    return switch (s) {
      OrderStatus.processing => 1,
      OrderStatus.shipped => 3,
      OrderStatus.outForDelivery => 4,
      OrderStatus.delivered => 5,
      OrderStatus.cancelled => 1,
    };
  }

  /// ETA label for the hero pill.
  String etaFor(String id) {
    final st = statusOf(id);
    if (st == OrderStatus.delivered) return 'Delivered';
    if (st == OrderStatus.cancelled) return 'Cancelled';
    return 'ETA ${arrivalWindowFor(id)}';
  }

  /// Customer-facing arrival window for an active order.
  /// Terminal statuses return their label instead of a window.
  String arrivalWindowFor(String id) {
    final st = statusOf(id);
    final order = byId(id);
    final kitchen = order?.restaurantId == null
        ? null
        : RestaurantRepo.byId(order!.restaurantId!);
    final base = kitchen?.etaMinutes ?? 35;
    return switch (st) {
      OrderStatus.delivered => 'Delivered',
      OrderStatus.cancelled => 'Cancelled',
      OrderStatus.outForDelivery => '10-15 mins',
      OrderStatus.shipped => '${_lo(base, 10)}-$base mins',
      _ => '${_lo(base, 5)}-${base + 5} mins',
    };
  }

  int _lo(int base, int offset) {
    final v = base - offset;
    return v < 15 ? 15 : v;
  }
}
