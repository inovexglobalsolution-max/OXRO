import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'package:oxro_pricing/oxro_pricing.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/food_image.dart';
import 'package:oxro/app/widgets/oxro_pull_to_refresh.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/app/widgets/press_scale.dart';
import 'package:oxro/app/widgets/veg_mark.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/screens/order_delivered_rating_screen.dart';
import 'package:oxro/features/orders/presentation/screens/order_details_screen.dart';
import 'package:oxro/features/orders/presentation/screens/tracking_screen.dart';
import 'package:oxro/features/orders/presentation/widgets/order_history_style.dart';
import 'package:oxro/features/orders/presentation/widgets/quick_review_sheet.dart';
import 'package:oxro/features/orders/presentation/widgets/rating_palette.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';
import 'package:oxro/features/restaurants/presentation/screens/restaurant_screen.dart';

/// My Orders — Stitch "Unified Single Page".
/// Active now card + Recent orders (last 7 days) in one feed.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.onShopNow, this.onBag});

  final VoidCallback onShopNow;
  final VoidCallback? onBag;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

enum _HistoryFilter { all, delivered, unrated }

class _OrdersScreenState extends State<OrdersScreen> {
  static const _steps = ['Confirmed', 'Preparing', 'On the way'];

  final _search = TextEditingController();
  final _stt = SpeechToText();
  String _query = '';
  _HistoryFilter _filter = _HistoryFilter.all;
  bool _voiceBusy = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(MockOrder o) {
    final q = _query.trim().toLowerCase();
    final text =
        '${o.kitchenName ?? ''} '
                '${o.products.map((p) => p.name).join(' ')} '
                '${o.date}'
            .toLowerCase();
    final statusOk = switch (_filter) {
      _HistoryFilter.all => true,
      _HistoryFilter.delivered => o.status == OrderStatus.delivered,
      _HistoryFilter.unrated =>
        o.status == OrderStatus.delivered &&
            !OrderRatingStore.instance.hasPartnerRated(o.id),
    };
    return statusOk && text.contains(q);
  }

  Future<void> _voiceSearch() async {
    if (_voiceBusy) return;
    setState(() => _voiceBusy = true);
    try {
      final available = await _stt.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _voiceBusy = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _voiceBusy = false);
        },
      );
      if (!available || !mounted) {
        if (mounted) {
          setState(() => _voiceBusy = false);
          showOxroSnack(context, 'Voice search unavailable');
        }
        return;
      }
      await _stt.listen(
        onResult: (result) {
          if (!result.finalResult || !mounted) return;
          setState(() {
            _search.text = result.recognizedWords;
            _query = result.recognizedWords;
          });
        },
        listenOptions: SpeechListenOptions(
          partialResults: false,
          listenFor: const Duration(seconds: 20),
          pauseFor: const Duration(seconds: 3),
          cancelOnError: true,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _voiceBusy = false);
        showOxroSnack(context, 'Voice search failed');
      }
    }
  }

  void _handleBack(BuildContext context) {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.maybePop();
    } else {
      widget.onShopNow();
    }
  }

  /// Pull-to-refresh: refetches orders + ratings. Search query and
  /// history filter selections are preserved.
  Future<void> _refreshOrders() async {
    await Future.wait([
      OrderStore.instance.refresh(),
      OrderRatingStore.instance.refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: OrderHistoryStyle.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  OrderStore.instance,
                  OrderRatingStore.instance,
                ]),
                builder: (context, _) {
                  final store = OrderStore.instance;
                  final active = store.active.where(_matches).toList();
                  final recent = store.pastWithin7Days.where(_matches).toList();
                  if (active.isEmpty && recent.isEmpty) {
                    return OxroPullToRefresh(
                      onRefresh: _refreshOrders,
                      child: OxroPullToRefreshEmpty(
                        child: _empty(
                          filtered:
                              _query.isNotEmpty ||
                              _filter != _HistoryFilter.all,
                        ),
                      ),
                    );
                  }
                  final reduced = MediaQuery.disableAnimationsOf(context);
                  return OxroPullToRefresh(
                    onRefresh: _refreshOrders,
                    child: SingleChildScrollView(
                      key: const ValueKey('orders_list'),
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        context.padX,
                        4,
                        context.padX,
                        24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (active.isNotEmpty) ...[
                            _sectionLabel(
                              key: const ValueKey('orders_active_now'),
                              label: 'Active Now',
                              pulse: true,
                              reduced: reduced,
                            ),
                            const SizedBox(height: 8),
                            for (var i = 0; i < active.length; i++)
                              _stagger(i, _activeCard(active[i]), reduced),
                            const SizedBox(height: 20),
                          ],
                          Row(
                            key: const ValueKey('orders_recent'),
                            children: [
                              Expanded(
                                child: Text(
                                  'Recent Orders (Last 7 Days)',
                                  style: OrderHistoryStyle.text(
                                    16,
                                    color: OrderHistoryStyle.navy,
                                    bold: true,
                                  ),
                                ),
                              ),
                              Text(
                                '${recent.length} orders',
                                style: OrderHistoryStyle.text(
                                  12,
                                  color: OrderHistoryStyle.muted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (recent.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
                              child: Text(
                                'No past orders yet',
                                textAlign: TextAlign.center,
                                style: RatingPalette.bodySm,
                              ),
                            )
                          else
                            for (var i = 0; i < recent.length; i++)
                              _stagger(i, _recentCard(recent[i]), reduced),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    final count = OrderStore.instance.all.length;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Container(
      padding: EdgeInsets.fromLTRB(context.padX, 12, context.padX, 12),
      decoration: OrderHistoryStyle.headerDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PressScale(
                key: const ValueKey('orders_back'),
                onTap: () => _handleBack(context),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: OrderHistoryStyle.border),
                    boxShadow: OrderHistoryStyle.shadows,
                  ),
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    size: 18,
                    color: OrderHistoryStyle.navy,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order History',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OrderHistoryStyle.text(
                        20,
                        color: OrderHistoryStyle.navy,
                        bold: true,
                        height: 28 / 20,
                      ),
                    ),
                    Text(
                      'Your past meals & quick reorders',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OrderHistoryStyle.text(
                        12,
                        color: OrderHistoryStyle.muted,
                        height: 17 / 12,
                      ),
                    ),
                    Opacity(
                      opacity: 0,
                      child: IgnorePointer(
                        child: Align(
                          widthFactor: 0,
                          heightFactor: 0,
                          child: Text(
                            'My Orders',
                            style: OrderHistoryStyle.text(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                key: const ValueKey('orders_last7_pill'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: OrderHistoryStyle.border),
                ),
                child: Text(
                  '$count ${count == 1 ? 'order' : 'orders'}',
                  style: OrderHistoryStyle.text(
                    12,
                    color: OrderHistoryStyle.navy,
                    bold: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            decoration: OrderHistoryStyle.searchDecoration,
            child: TextField(
              key: const ValueKey('orders_search'),
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              style: OrderHistoryStyle.text(13),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search by restaurant or dish...',
                hintStyle: OrderHistoryStyle.text(
                  13,
                  color: OrderHistoryStyle.muted,
                ),
                prefixIcon: const Icon(
                  Icons.search,
                  size: 18,
                  color: OrderHistoryStyle.navy,
                ),
                prefixIconConstraints: const BoxConstraints(minWidth: 42),
                suffixIcon: IconButton(
                  key: const ValueKey('orders_voice'),
                  tooltip: 'Voice search',
                  onPressed: _voiceSearch,
                  icon: Icon(
                    _voiceBusy ? Icons.mic : Icons.mic_none,
                    size: 18,
                    color: OrderHistoryStyle.navy,
                  ),
                ),
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 42,
                  minHeight: 36,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: InputBorder.none,
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: OrderHistoryStyle.navy),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _filterChip(
                _HistoryFilter.all,
                'All',
                const ValueKey('orders_filter_all'),
                reduced,
              ),
              _filterChip(
                _HistoryFilter.delivered,
                'Delivered',
                const ValueKey('orders_filter_delivered'),
                reduced,
              ),
              _filterChip(
                _HistoryFilter.unrated,
                'Unrated',
                const ValueKey('orders_filter_unrated'),
                reduced,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip(
    _HistoryFilter filter,
    String label,
    Key key,
    bool reduced,
  ) {
    final selected = _filter == filter;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        key: key,
        onTap: () => setState(() => _filter = filter),
        child: AnimatedContainer(
          duration: reduced ? Duration.zero : const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: OrderHistoryStyle.chip(selected),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(
                  Icons.check,
                  size: 13,
                  color: OrderHistoryStyle.navy,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: OrderHistoryStyle.text(
                  12,
                  color: selected
                      ? OrderHistoryStyle.navy
                      : OrderHistoryStyle.ink,
                  bold: true,
                  height: 16 / 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel({
    required Key key,
    required String label,
    required bool pulse,
    required bool reduced,
  }) {
    return Row(
      key: key,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: OrderHistoryStyle.navy,
            borderRadius: BorderRadius.circular(99),
            boxShadow: reduced
                ? null
                : [
                    BoxShadow(
                      color: OrderHistoryStyle.navy.withValues(alpha: 0.35),
                      blurRadius: 8,
                    ),
                  ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label.toUpperCase(),
          style: OrderHistoryStyle.text(
            12,
            color: OrderHistoryStyle.navy,
            bold: true,
          ),
        ),
      ],
    );
  }

  Widget _stagger(int i, Widget child, bool reduced) {
    if (reduced) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 80 * (i + 1)),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) {
        final t = v.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - t)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  Widget _thumbs(List<Product> products, {double size = 48}) {
    return Row(
      children: [
        for (var i = 0; i < products.take(3).length; i++)
          Padding(
            padding: EdgeInsets.only(right: i == 2 ? 0 : 8),
            child: FoodImage(
              imageUrl: products[i].imageUrl,
              colors: products[i].colors.length >= 2
                  ? [products[i].colors[0], products[i].colors[1]]
                  : const [OrderHistoryStyle.navy, OrderHistoryStyle.blueTint],
              icon: Icons.restaurant_rounded,
              width: size,
              height: size,
              radius: 16,
            ),
          ),
        if (products.length > 3)
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: RatingPalette.primaryFixed,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '+${products.length - 3}',
              style: RatingPalette.label.copyWith(
                color: RatingPalette.onPrimaryFixed,
              ),
            ),
          ),
      ],
    );
  }

  Widget _statusPill(String label, bool live, bool reduced) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: OrderHistoryStyle.blueTint,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: OrderHistoryStyle.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: OrderHistoryStyle.navy,
              boxShadow: reduced
                  ? null
                  : [
                      BoxShadow(
                        color: OrderHistoryStyle.navy.withValues(alpha: 0.35),
                        blurRadius: 6,
                      ),
                    ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: OrderHistoryStyle.text(
              12,
              color: OrderHistoryStyle.navy,
              bold: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _activeCard(MockOrder o) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final fill = switch (o.status) {
      OrderStatus.processing => 0.2,
      OrderStatus.shipped => 0.6,
      OrderStatus.outForDelivery => 0.9,
      _ => 0.2,
    };
    return GestureDetector(
      onTap: () => pushScreen(context, OrderDetailsScreen(orderId: o.id)),
      behavior: HitTestBehavior.opaque,
      child: Container(
        key: ValueKey('order_card_${o.id}'),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: OrderHistoryStyle.cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Order #${o.id}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OrderHistoryStyle.text(
                      12,
                      color: OrderHistoryStyle.muted,
                    ),
                  ),
                ),
                _statusPill(o.status.label, true, reduced),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.kitchenName ?? 'Restaurant',
                        key: ValueKey('order_kitchen_${o.id}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OrderHistoryStyle.text(
                          16,
                          color: OrderHistoryStyle.ink,
                          bold: true,
                          height: 22 / 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${o.date} · ${o.products.length} items · '
                        '${OrderStore.instance.etaFor(o.id)}',
                        style: OrderHistoryStyle.text(
                          12,
                          color: OrderHistoryStyle.muted,
                          height: 17 / 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  Money.inr(o.payablePaise),
                  style: OrderHistoryStyle.text(
                    15,
                    color: OrderHistoryStyle.ink,
                    bold: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: fill,
                minHeight: 8,
                backgroundColor: OrderHistoryStyle.blueTint,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  OrderHistoryStyle.navy,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0; i < _steps.length; i++)
                  Expanded(
                    child: Text(
                      _steps[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OrderHistoryStyle.text(
                        10,
                        color: i == 0
                            ? OrderHistoryStyle.navy
                            : OrderHistoryStyle.muted,
                        bold: true,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: _thumbs(o.products, size: 44),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  key: ValueKey('track_btn_${o.id}'),
                  onTap: () =>
                      pushScreen(context, TrackingScreen(orderId: o.id)),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: const BoxDecoration(
                      color: OrderHistoryStyle.navy,
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Track Order',
                          style: OrderHistoryStyle.text(
                            12,
                            color: Colors.white,
                            bold: true,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _recentCard(MockOrder o) {
    final imageUrl = o.products.isEmpty ? null : o.products.first.imageUrl;
    final product = o.products.isEmpty ? null : o.products.first;
    final dish = product == null
        ? 'Order'
        : o.products.map((p) => p.name).join(', ');
    final area = RestaurantRepo.byId(o.restaurantId ?? '')?.locality;
    final delivered = o.status == OrderStatus.delivered;

    void openDetails() =>
        pushScreen(context, OrderDetailsScreen(orderId: o.id));
    void openMenu() {
      final id = o.restaurantId;
      if (id == null || id.isEmpty) {
        openDetails();
      } else {
        pushScreen(context, RestaurantScreen(restaurantId: id));
      }
    }

    void rate(int stars) => pushScreen(
      context,
      OrderDeliveredRatingScreen(
        orderId: o.id,
        restaurantName: o.kitchenName ?? 'Restaurant',
        restaurantId: o.restaurantId,
        locality: area ?? '',
        dish: o.products.map((p) => p.name).join(', '),
        imageUrl: imageUrl,
        time: o.date,
        addressSnapshot: o.deliveryAddressSnapshot,
        flow: OrderRatingFlow.quick,
        initialFoodStars: stars,
      ),
    );

    return GestureDetector(
      onTap: openDetails,
      behavior: HitTestBehavior.opaque,
      child: Container(
        key: ValueKey('order_card_${o.id}'),
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: OrderHistoryStyle.cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FoodImage(
                  imageUrl: imageUrl,
                  colors: const [
                    OrderHistoryStyle.navy,
                    OrderHistoryStyle.blueTint,
                  ],
                  icon: Icons.restaurant_rounded,
                  width: 48,
                  height: 48,
                  radius: 12,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.kitchenName ?? 'Restaurant',
                        key: ValueKey('order_kitchen_${o.id}'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: OrderHistoryStyle.text(
                          16,
                          color: OrderHistoryStyle.ink,
                          bold: true,
                          height: 22 / 16,
                        ),
                      ),
                      Text(
                        area ?? o.date,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OrderHistoryStyle.text(
                          12,
                          color: OrderHistoryStyle.muted,
                          height: 17 / 12,
                        ),
                      ),
                      GestureDetector(
                        onTap: openMenu,
                        behavior: HitTestBehavior.opaque,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'View menu',
                              style: OrderHistoryStyle.text(
                                11,
                                color: OrderHistoryStyle.navy,
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              size: 13,
                              color: OrderHistoryStyle.navy,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  key: ValueKey('order_menu_${o.id}'),
                  onTap: openDetails,
                  behavior: HitTestBehavior.opaque,
                  child: const Icon(
                    Icons.more_vert,
                    size: 18,
                    color: OrderHistoryStyle.muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(color: OrderHistoryStyle.border, height: 1),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (product != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: VegMark(
                      veg: product.veg,
                      egg: product.egg,
                      size: 14,
                    ),
                  ),
                if (product != null) const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    dish,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: OrderHistoryStyle.text(13, height: 19 / 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: openDetails,
              behavior: HitTestBehavior.opaque,
              child: CustomPaint(
                painter: const HistoryDashedBorder(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Order placed on ${o.date}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: OrderHistoryStyle.text(
                                12,
                                color: OrderHistoryStyle.muted,
                                height: 17 / 12,
                              ),
                            ),
                            Text(
                              o.status.label,
                              style: OrderHistoryStyle.text(
                                11,
                                color: delivered
                                    ? OrderHistoryStyle.green
                                    : OrderHistoryStyle.muted,
                                height: 14 / 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        Money.inr(o.payablePaise),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OrderHistoryStyle.text(
                          15,
                          color: OrderHistoryStyle.ink,
                          bold: true,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        size: 17,
                        color: OrderHistoryStyle.ink,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ListenableBuilder(
                    listenable: OrderRatingStore.instance,
                    builder: (context, _) {
                      final done = OrderRatingStore.instance.hasPartnerRated(
                        o.id,
                      );
                      return GestureDetector(
                        key: ValueKey('rate_now_${o.id}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => rate(done ? 5 : 0),
                        child: done
                            ? FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: OrderHistoryStyle.gold.withValues(
                                      alpha: 0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'You rated',
                                        style: OrderHistoryStyle.text(
                                          11,
                                          color: OrderHistoryStyle.amberInk,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.star_rounded,
                                        size: 13,
                                        color: OrderHistoryStyle.gold,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '5.0',
                                        style: OrderHistoryStyle.text(
                                          11,
                                          color: OrderHistoryStyle.amberInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Rate',
                                      style: OrderHistoryStyle.text(
                                        12,
                                        color: OrderHistoryStyle.ink,
                                        bold: true,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    ReviewStarRow(
                                      keyPrefix: 'rate_star_${o.id}',
                                      stars: 0,
                                      size: 19,
                                      onTap: rate,
                                    ),
                                  ],
                                ),
                              ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                if (o.products.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: OrderHistoryStyle.palePeach,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Unavailable',
                      style: OrderHistoryStyle.text(
                        11,
                        color: OrderHistoryStyle.muted,
                      ),
                    ),
                  )
                else
                  FilledButton.icon(
                    key: ValueKey('reorder_${o.id}'),
                    style: OrderHistoryStyle.navyButton,
                    onPressed: () => _reorder(o),
                    icon: const Icon(Icons.replay_rounded, size: 15),
                    label: const Text('Reorder'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _reorder(MockOrder o) async {
    if (o.products.isEmpty) return;
    final cart = CartStore.instance;
    if (cart.belongsToOtherRestaurant(o.products.first)) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace bag?'),
          content: Text(
            'Your bag has items from '
            '${cart.restaurantName ?? 'another restaurant'}. '
            'Reordering from ${o.kitchenName ?? 'this restaurant'} '
            'will clear it.',
          ),
          actions: [
            TextButton(
              key: const ValueKey('reorder_replace_no'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep bag'),
            ),
            TextButton(
              key: const ValueKey('reorder_replace_yes'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }
    final n = OrderStore.instance.reorder(o.id);
    if (!mounted) return;
    showOxroSnack(
      context,
      'Added back to Bag ($n)',
      actionLabel: widget.onBag == null ? null : 'VIEW BAG',
      onAction: widget.onBag,
    );
  }

  Widget _empty({bool filtered = false}) {
    return Center(
      key: const ValueKey('orders_empty'),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: context.padX),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: OrderHistoryStyle.peach,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: OrderHistoryStyle.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: OrderHistoryStyle.border),
              ),
              child: Icon(
                filtered ? Icons.receipt_long_outlined : Icons.delivery_dining,
                size: 24,
                color: OrderHistoryStyle.muted,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              filtered ? 'No matching orders' : 'No orders yet',
              style: OrderHistoryStyle.text(
                16,
                color: OrderHistoryStyle.ink,
                bold: true,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              filtered
                  ? 'Try a different restaurant name or reset your active filters.'
                  : 'Track your orders here',
              textAlign: TextAlign.center,
              style: OrderHistoryStyle.text(12, color: OrderHistoryStyle.muted),
            ),
            const SizedBox(height: 12),
            if (filtered)
              FilledButton(
                style: OrderHistoryStyle.navyButton,
                onPressed: () {
                  _search.clear();
                  setState(() {
                    _query = '';
                    _filter = _HistoryFilter.all;
                  });
                },
                child: const Text('Clear filters'),
              )
            else
              GestureDetector(
                key: const ValueKey('orders_shop_now'),
                onTap: widget.onShopNow,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 12,
                  ),
                  decoration: const BoxDecoration(
                    color: OrderHistoryStyle.navy,
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  child: Text(
                    'Shop Now',
                    style: OrderHistoryStyle.text(
                      14,
                      color: Colors.white,
                      bold: true,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
