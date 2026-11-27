import 'package:flutter/material.dart';

import 'package:oxro/features/orders/data/order_rating_store.dart';

/// Rating badge that folds the customer's own order ratings into the
/// catalogue average — the seeded mean stays intact.
class AdjustedRestaurantRating extends StatelessWidget {
  const AdjustedRestaurantRating({
    super.key,
    required this.restaurantId,
    required this.base,
    required this.baseCount,
    required this.builder,
    this.restaurantName,
  });

  final String restaurantId;
  final String? restaurantName;
  final double base;
  final int baseCount;
  final Widget Function(double rating) builder;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: OrderRatingStore.instance,
      builder: (context, _) => builder(
        OrderRatingStore.instance.adjustedRestaurantRating(
          restaurantId: restaurantId,
          restaurantName: restaurantName,
          base: base,
          baseCount: baseCount,
        ),
      ),
    );
  }
}

class AdjustedPartnerRating extends StatelessWidget {
  const AdjustedPartnerRating({
    super.key,
    required this.base,
    required this.baseCount,
    required this.builder,
    this.partnerId,
    this.partnerName,
  });

  final String? partnerId;
  final String? partnerName;
  final double base;
  final int baseCount;
  final Widget Function(double rating) builder;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: OrderRatingStore.instance,
      builder: (context, _) => builder(
        OrderRatingStore.instance.adjustedPartnerRating(
          partnerId: partnerId,
          partnerName: partnerName,
          base: base,
          baseCount: baseCount,
        ),
      ),
    );
  }
}
