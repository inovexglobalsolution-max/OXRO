import 'package:flutter/material.dart';

import 'package:oxro_pricing/oxro_pricing.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/food_image.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/app/widgets/press_scale.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/screens/order_details_screen.dart';
import 'package:oxro/features/orders/presentation/screens/tracking_screen.dart';
import 'package:oxro/features/orders/presentation/widgets/quick_review_sheet.dart';
import 'package:oxro/features/orders/presentation/widgets/rating_palette.dart';

/// My Orders — Stitch "Unified Single Page".
/// Active now card + Recent orders (last 7 days) in one feed.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.onShopNow, this.onBag});

  final VoidCallback onShopNow;
  final VoidCallback? onBag;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  static const _steps = ['Confirmed', 'Preparing', 'On the way'];

  void _handleBack(BuildContext context) {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.maybePop();
    } else {
      widget.onShopNow();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RatingPalette.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(context.padX, 12, context.padX, 8),
              child: Row(
                children: [
                  PressScale(
                    key: const ValueKey('orders_back'),
                    onTap: () => _handleBack(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        size: 20,
                        color: RatingPalette.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'My Orders',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Epilogue',
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: RatingPalette.onSurface,
                      ),
                    ),
                  ),
                  Container(
                    key: const ValueKey('orders_last7_pill'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: RatingPalette.surfaceLow,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                          color: RatingPalette.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Last 7 Days',
                          style: RatingPalette.label.copyWith(
                            color: RatingPalette.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: OrderStore.instance,
                builder: (context, _) {
                  final store = OrderStore.instance;
                  final active = store.active;
                  final recent = store.pastWithin7Days;
                  if (active.isEmpty && store.past.isEmpty) {
                    return _empty();
                  }
                  final reduced = MediaQuery.disableAnimationsOf(context);
                  return ListView(
                    key: const ValueKey('orders_list'),
                    padding: EdgeInsets.fromLTRB(
                      context.padX,
                      4,
                      context.padX,
                      24,
                    ),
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
                              style: RatingPalette.headline,
                            ),
                          ),
                          Text(
                            '${recent.length} orders',
                            style: RatingPalette.label.copyWith(
                              color: RatingPalette.onSurfaceVariant,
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
                  );
                },
              ),
            ),
          ],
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
            color: RatingPalette.primaryContainer,
            borderRadius: BorderRadius.circular(999),
            boxShadow: reduced
                ? null
                : [
                    BoxShadow(
                      color: RatingPalette.primaryContainer.withValues(
                        alpha: 0.5,
                      ),
                      blurRadius: 8,
                    ),
                  ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label.toUpperCase(),
          style: RatingPalette.label.copyWith(
            color: RatingPalette.onSurface,
            fontWeight: FontWeight.w700,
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
                  : const [
                      RatingPalette.primary,
                      RatingPalette.primaryContainer,
                    ],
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
        color: RatingPalette.primaryFixed,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: RatingPalette.primaryContainer,
              boxShadow: reduced
                  ? null
                  : [
                      BoxShadow(
                        color: RatingPalette.primaryContainer.withValues(
                          alpha: 0.6,
                        ),
                        blurRadius: 6,
                      ),
                    ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: RatingPalette.label.copyWith(
              color: RatingPalette.onPrimaryFixed,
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
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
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
                    style: RatingPalette.label.copyWith(
                      color: RatingPalette.onSurfaceVariant,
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
                        style: RatingPalette.headlineMd,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${o.date} · ${o.products.length} items · '
                        '${OrderStore.instance.etaFor(o.id)}',
                        style: RatingPalette.bodySm,
                      ),
                    ],
                  ),
                ),
                Text(Money.inr(o.payablePaise), style: RatingPalette.headline),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: fill,
                minHeight: 8,
                backgroundColor: RatingPalette.surfaceLow,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  RatingPalette.primaryContainer,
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
                      style: RatingPalette.labelSm.copyWith(
                        color: i == 0
                            ? RatingPalette.primary
                            : RatingPalette.onSurfaceVariant,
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
                      color: RatingPalette.primaryContainer,
                      borderRadius: BorderRadius.all(Radius.circular(999)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Track Order',
                          style: RatingPalette.label.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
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
    final dish = o.products.isEmpty ? 'Order' : o.products.first.name;
    final rated = OrderRatingStore.instance.hasPartnerRated(o.id);
    return GestureDetector(
      onTap: () => pushScreen(context, OrderDetailsScreen(orderId: o.id)),
      behavior: HitTestBehavior.opaque,
      child: Container(
        key: ValueKey('order_card_${o.id}'),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FoodImage(
                  imageUrl: imageUrl,
                  colors: const [
                    RatingPalette.primary,
                    RatingPalette.primaryContainer,
                  ],
                  icon: Icons.restaurant_rounded,
                  width: 56,
                  height: 56,
                  radius: 16,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.kitchenName ?? 'Restaurant',
                        key: ValueKey('order_kitchen_${o.id}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RatingPalette.label.copyWith(
                          color: RatingPalette.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        dish,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RatingPalette.body,
                      ),
                      Text(o.date, style: RatingPalette.bodySm),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Money.inr(o.payablePaise),
                      style: RatingPalette.headline,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: RatingPalette.secondaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        o.status.label,
                        style: RatingPalette.labelSm.copyWith(
                          color: RatingPalette.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ListenableBuilder(
                    listenable: OrderRatingStore.instance,
                    builder: (context, _) {
                      final done = OrderRatingStore.instance.hasPartnerRated(
                        o.id,
                      );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: ReviewStarRow(
                              keyPrefix: 'rate_star_${o.id}',
                              stars: done ? 5 : 0,
                              size: 20,
                              onTap: (stars) => showQuickReviewSheet(
                                context,
                                orderId: o.id,
                                restaurantId: o.restaurantId,
                                restaurantName: o.kitchenName ?? '',
                                imageUrl: imageUrl,
                                products: o.products,
                                initialStars: stars,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            done
                                ? 'Tap to edit rating'
                                : 'Tap any star to rate',
                            style: RatingPalette.labelSm.copyWith(
                              color: RatingPalette.onSurfaceVariant,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                GestureDetector(
                  key: ValueKey('rate_now_${o.id}'),
                  onTap: () => showQuickReviewSheet(
                    context,
                    orderId: o.id,
                    restaurantId: o.restaurantId,
                    restaurantName: o.kitchenName ?? '',
                    imageUrl: imageUrl,
                    products: o.products,
                    initialStars: 5,
                  ),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: RatingPalette.primaryFixed,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      rated ? 'Rated ★' : 'Rate',
                      style: RatingPalette.label.copyWith(
                        color: RatingPalette.onPrimaryFixed,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  key: ValueKey('reorder_${o.id}'),
                  onTap: () => _reorder(o),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: const BoxDecoration(
                      color: RatingPalette.primaryContainer,
                      borderRadius: BorderRadius.all(Radius.circular(999)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.replay_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Reorder',
                          style: RatingPalette.label.copyWith(
                            color: Colors.white,
                          ),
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

  Widget _empty() {
    return Center(
      key: const ValueKey('orders_empty'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: RatingPalette.surfaceLow,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.delivery_dining,
              size: 36,
              color: RatingPalette.primary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'No orders yet',
            style: TextStyle(
              fontFamily: 'Epilogue',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: RatingPalette.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text('Track your orders here', style: RatingPalette.bodySm),
          const SizedBox(height: 16),
          GestureDetector(
            key: const ValueKey('orders_shop_now'),
            onTap: widget.onShopNow,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              decoration: const BoxDecoration(
                color: RatingPalette.primaryContainer,
                borderRadius: BorderRadius.all(Radius.circular(22)),
              ),
              child: const Text(
                'Shop Now',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
