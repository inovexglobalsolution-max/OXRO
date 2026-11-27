import 'package:flutter/material.dart';

import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/screens/tracking_screen.dart';

/// Five stages from the supplied Live Order Updates Card design.
enum _OrderStage { preparing, ready, pickedup, arriving, delivered }

class _StageStyle {
  const _StageStyle(
    this.title,
    this.subtitle,
    this.eta,
    this.accent,
    this.backgroundStart,
    this.backgroundEnd,
    this.border,
    this.iconBorder,
  );

  final String title, subtitle, eta;
  final Color accent, backgroundStart, backgroundEnd, border, iconBorder;
}

const _styles = <_StageStyle>[
  _StageStyle(
    'Preparing your food',
    'Currently in progress',
    '23 mins',
    Color(0xFFFF5A1F),
    Color(0xFFFFF7ED),
    Color(0xFFFFEDD5),
    Color(0x42FF5A1F),
    Color(0x38FF5A1F),
  ),
  _StageStyle(
    'Food is ready',
    'Waiting for pickup',
    '18 mins',
    Color(0xFFD97706),
    Color(0xFFFFFBEB),
    Color(0xFFFEF3C7),
    Color(0x47D97706),
    Color(0x3DD97706),
  ),
  _StageStyle(
    'Order picked up',
    'Delivery partner is on the way',
    '12 mins',
    Color(0xFF2563EB),
    Color(0xFFEFF6FF),
    Color(0xFFDBEAFE),
    Color(0x422563EB),
    Color(0x382563EB),
  ),
  _StageStyle(
    'Arriving shortly',
    'Partner is near your location',
    '3 mins',
    Color(0xFF7C3AED),
    Color(0xFFF5F3FF),
    Color(0xFFEDE9FE),
    Color(0x427C3AED),
    Color(0x387C3AED),
  ),
  _StageStyle(
    'Order delivered',
    'Enjoy your meal!',
    'Delivered',
    Color(0xFF047857),
    Color(0xFFECFDF5),
    Color(0xFFA7F3D0),
    Color(0x4D047857),
    Color(0x3D047857),
  ),
];

_OrderStage _stageFor(OrderStatus status) => switch (status) {
  OrderStatus.processing => _OrderStage.preparing,
  OrderStatus.shipped => _OrderStage.ready,
  OrderStatus.outForDelivery => _OrderStage.pickedup,
  OrderStatus.delivered || OrderStatus.cancelled => _OrderStage.delivered,
};

/// Live order card shown on Home while at least one order is in flight.
/// Tap → that order's tracking screen. Auto-hides when every order is
/// delivered or cancelled (store-driven).
class ActiveOrderBanner extends StatefulWidget {
  const ActiveOrderBanner({super.key});

  @override
  State<ActiveOrderBanner> createState() => _ActiveOrderBannerState();
}

class _ActiveOrderBannerState extends State<ActiveOrderBanner> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: OrderStore.instance,
      builder: (context, _) {
        final active = OrderStore.instance.active;
        if (active.isEmpty) return const SizedBox.shrink();
        final order = active.first;
        final extra = active.length - 1;
        final label = extra > 0
            ? 'Order on the way · +$extra more'
            : 'Your order is on the way';
        final stage = _stageFor(order.status);
        final style = _styles[stage.index];
        final delivered = stage == _OrderStage.delivered;
        final etaLabel = delivered ? 'status' : 'arriving in';
        final moving =
            !MediaQuery.disableAnimationsOf(context) &&
            TickerMode.valuesOf(context).enabled &&
            CustomerIdentity.networkEnabled;
        final asset =
            'assets/order_status/${stage.name}.${moving ? 'webp' : 'png'}';

        return Padding(
          padding: EdgeInsets.fromLTRB(context.padX, 8, context.padX, 0),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: context.maxContentW),
              child: Semantics(
                button: true,
                label:
                    'Live order status: ${style.title}, ${style.subtitle}, $etaLabel ${style.eta}',
                child: GestureDetector(
                  key: const ValueKey('home_active_order_banner'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () =>
                      pushScreen(context, TrackingScreen(orderId: order.id)),
                  onTapDown: (_) => setState(() => _pressed = true),
                  onTapUp: (_) => setState(() => _pressed = false),
                  onTapCancel: () => setState(() => _pressed = false),
                  child: AnimatedScale(
                    scale: _pressed ? .985 : 1,
                    duration: const Duration(milliseconds: 180),
                    curve: const Cubic(.34, 1.56, .64, 1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeInOut,
                      constraints: BoxConstraints(minHeight: context.rs(68)),
                      padding: EdgeInsets.fromLTRB(
                        context.rs(12),
                        context.rs(9),
                        context.rs(10),
                        context.rs(9),
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [style.backgroundStart, style.backgroundEnd],
                        ),
                        borderRadius: BorderRadius.circular(context.rs(18)),
                        border: Border.all(color: style.border),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x240A2472),
                            blurRadius: 26,
                            offset: Offset(0, 10),
                          ),
                          BoxShadow(
                            color: Color(0x0F0F172A),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      foregroundDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(context.rs(18)),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x80FFFFFF), Color(0x00FFFFFF)],
                          stops: [0, .025],
                        ),
                      ),
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            width: context.rs(46),
                            height: context.rs(46),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                context.rs(14),
                              ),
                              color: const Color(0xEBFFFFFF),
                              border: Border.all(color: style.iconBorder),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x120F172A),
                                  blurRadius: 8,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            foregroundDecoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                context.rs(14),
                              ),
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0xA0FFFFFF), Color(0x00FFFFFF)],
                                stops: [0, .04],
                              ),
                            ),
                            child: Image.asset(
                              asset,
                              key: ValueKey(asset),
                              width: context.rs(44),
                              height: context.rs(44),
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                              excludeFromSemantics: true,
                            ),
                          ),
                          SizedBox(width: context.rs(12)),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: context.font(15),
                                          height: 20 / 15,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -.15,
                                          color: const Color(0xFF1B1B20),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Text(
                                      '▸',
                                      style: TextStyle(
                                        color: Color(0xFFAE3200),
                                        fontSize: 12,
                                        height: 1,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  style.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: context.font(12),
                                    height: 16 / 12,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF5C5E69),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (
                                        var i = 0;
                                        i < _OrderStage.values.length;
                                        i++
                                      ) ...[
                                        if (i > 0) const SizedBox(width: 3),
                                        AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 250,
                                          ),
                                          height: 3,
                                          width: i == stage.index ? 18 : 10,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            color: i < stage.index
                                                ? const Color(0xFF10B981)
                                                : i == stage.index
                                                ? style.accent
                                                : const Color(0xFFE2E8F0),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: context.rs(10)),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: context.rs(11),
                              vertical: context.rs(6),
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF047857),
                              borderRadius: BorderRadius.circular(
                                context.rs(12),
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x4D047857),
                                  blurRadius: 10,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  etaLabel,
                                  style: TextStyle(
                                    fontSize: context.font(11),
                                    height: 14 / 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -.1,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  style.eta,
                                  style: TextStyle(
                                    fontSize: context.font(13),
                                    height: 16 / 13,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -.1,
                                    color: Colors.white,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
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
            ),
          ),
        );
      },
    );
  }
}
