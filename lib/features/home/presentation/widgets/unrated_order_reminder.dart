import 'package:flutter/material.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/food_image.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/screens/rate_delivery_partner_screen.dart';
import 'package:oxro/features/orders/presentation/widgets/rating_palette.dart';

const _amber = Color(0xFFD78900);
const _starOutline = Color(0xFF8C7164);
const _onPrimaryContainer = Color(0xFF582200);

class UnratedOrderReminder extends StatefulWidget {
  const UnratedOrderReminder({super.key});

  @override
  State<UnratedOrderReminder> createState() => _UnratedOrderReminderState();
}

class _UnratedOrderReminderState extends State<UnratedOrderReminder> {
  bool _dismissed = false;
  int _stars = 4;

  String _dateLabel(MockOrder order) {
    final at = order.deliveredAt;
    if (at == null) return order.date;
    final now = DateTime.now();
    final days = now.difference(at).inDays;
    final day = days == 0
        ? 'Today'
        : days == 1
        ? 'Yesterday'
        : '${at.day}/${at.month}';
    final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final minute = at.minute.toString().padLeft(2, '0');
    return '$day, $hour:$minute ${at.hour >= 12 ? 'PM' : 'AM'}';
  }

  MockOrder? _eligibleOrder(DateTime now) {
    for (final o in OrderStore.instance.past) {
      final at = o.deliveredAt;
      if (o.status == OrderStatus.delivered &&
          at != null &&
          !at.isAfter(now) &&
          now.difference(at) <= const Duration(hours: 48) &&
          (!OrderRatingStore.instance.hasPartnerRated(o.id) ||
              !OrderRatingStore.instance.hasRestaurantRated(o.id))) {
        return o;
      }
    }
    return null;
  }

  void _openRating(BuildContext context, MockOrder order) {
    final rating = OrderRatingStore.instance.forOrder(order.id);
    pushScreen(
      context,
      RateDeliveryPartnerScreen(
        orderId: order.id,
        partnerId: rating?.partnerId,
        partnerName: rating?.partnerName,
        restaurantId: order.restaurantId,
        restaurantName: order.kitchenName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        OrderStore.instance,
        OrderRatingStore.instance,
      ]),
      builder: (context, _) {
        if (_dismissed) return const SizedBox.shrink();
        final now = DateTime.now();
        final order = _eligibleOrder(now);
        if (order == null) return const SizedBox.shrink();

        final rating = OrderRatingStore.instance.forOrder(order.id);
        final products = order.products;
        final imageUrl = products.isEmpty ? null : products.first.imageUrl;
        final dish = products.isEmpty ? 'Your order' : products.first.name;
        final partner = (rating?.partnerName ?? '').trim().isEmpty
            ? 'Delivery partner'
            : rating!.partnerName;

        return Padding(
          padding: EdgeInsets.fromLTRB(context.padX, 8, context.padX, 0),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: context.maxContentW),
              child: Container(
                key: const ValueKey('home_unrated_reminder'),
                decoration: BoxDecoration(
                  color: RatingPalette.surfaceLowest,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x141E293B),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -32,
                        top: -32,
                        child: Container(
                          width: 128,
                          height: 128,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                RatingPalette.primaryFixed.withValues(
                                  alpha: 0.22,
                                ),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(context.rs(16)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: RatingPalette.surfaceLow,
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
                                            color: _amber.withValues(
                                              alpha: 0.25,
                                            ),
                                          ),
                                          child: Center(
                                            child: Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: _amber,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            'Pending Review • ${_dateLabel(order)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: RatingPalette.labelSm
                                                .copyWith(
                                                  color: RatingPalette
                                                      .onSurfaceVariant,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  key: const ValueKey('home_unrated_dismiss'),
                                  onTap: () =>
                                      setState(() => _dismissed = true),
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: RatingPalette.surfaceLow,
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: RatingPalette.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Stack(
                                  children: [
                                    FoodImage(
                                      imageUrl: imageUrl,
                                      colors: const [
                                        RatingPalette.primary,
                                        RatingPalette.primaryContainer,
                                      ],
                                      icon: Icons.restaurant_rounded,
                                      width: 64,
                                      height: 64,
                                      radius: 12,
                                    ),
                                    Positioned(
                                      right: 2,
                                      bottom: 2,
                                      child: Container(
                                        width: 20,
                                        height: 20,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: RatingPalette.surfaceLowest,
                                        ),
                                        child: const Icon(
                                          Icons.local_mall_outlined,
                                          size: 12,
                                          color: RatingPalette.primary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        order.kitchenName ?? 'Restaurant',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: RatingPalette.label.copyWith(
                                          color: RatingPalette.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        dish,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: RatingPalette.headline,
                                      ),
                                      Text(
                                        '$partner delivered your order smoothly & safely.',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: RatingPalette.bodySm,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: RatingPalette.surfaceLow.withValues(
                                  alpha: 0.7,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              for (var i = 1; i <= 5; i++)
                                                GestureDetector(
                                                  key: ValueKey(
                                                    'home_unrated_star_$i',
                                                  ),
                                                  onTap: () => setState(
                                                    () => _stars = i,
                                                  ),
                                                  behavior:
                                                      HitTestBehavior.opaque,
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 2,
                                                        ),
                                                    child: Icon(
                                                      i <= _stars
                                                          ? Icons.star_rounded
                                                          : Icons
                                                                .star_border_rounded,
                                                      size: 22,
                                                      color: i <= _stars
                                                          ? _amber
                                                          : _starOutline,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Tap to rate & share compliments',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: RatingPalette.labelSm.copyWith(
                                            color:
                                                RatingPalette.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    key: const ValueKey(
                                      'home_unrated_rate_now',
                                    ),
                                    onTap: () => _openRating(context, order),
                                    behavior: HitTestBehavior.opaque,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: RatingPalette.primaryContainer,
                                        borderRadius: BorderRadius.all(
                                          Radius.circular(999),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Rate Now',
                                            style: RatingPalette.label.copyWith(
                                              color: _onPrimaryContainer,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 16,
                                            color: _onPrimaryContainer,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
