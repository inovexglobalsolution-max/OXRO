import 'package:flutter/material.dart';
import 'package:oxro/app/theme/responsive.dart';

enum OrderStage { preparing, ready, pickedup, arriving, delivered }

class _StageStyle {
  const _StageStyle(
    this.title,
    this.subtitle,
    this.eta,
    this.accent,
    this.backgroundStart,
    this.backgroundEnd,
    this.border,
  );
  final String title, subtitle, eta;
  final Color accent, backgroundStart, backgroundEnd, border;
}

const _styles = <_StageStyle>[
  _StageStyle(
    'Preparing your food',
    'Currently in progress',
    '23 mins',
    Color(0xFFFF5A1F),
    Color(0xFFFFF7ED),
    Color(0xFFFFEDD5),
    Color(0x47FF5A1F),
  ),
  _StageStyle(
    'Food is ready',
    'Waiting for pickup',
    '18 mins',
    Color(0xFFD97706),
    Color(0xFFFFFBEB),
    Color(0xFFFEF3C7),
    Color(0x4DD97706),
  ),
  _StageStyle(
    'Order picked up',
    'Delivery partner is on the way',
    '12 mins',
    Color(0xFF2563EB),
    Color(0xFFEFF6FF),
    Color(0xFFDBEAFE),
    Color(0x472563EB),
  ),
  _StageStyle(
    'Arriving shortly',
    'Partner is near your location',
    '3 mins',
    Color(0xFF7C3AED),
    Color(0xFFF5F3FF),
    Color(0xFFEDE9FE),
    Color(0x477C3AED),
  ),
  _StageStyle(
    'Order delivered',
    'Enjoy your meal!',
    'Delivered',
    Color(0xFF047857),
    Color(0xFFECFDF5),
    Color(0xFFA7F3D0),
    Color(0x4D047857),
  ),
];

class LiveOrderCard extends StatefulWidget {
  const LiveOrderCard({
    super.key,
    this.stage = OrderStage.preparing,
    this.title,
    this.subtitle,
    this.eta,
    this.etaLabel,
    this.onTap,
    this.animateIcons = true,
    this.headlineFontFamily,
    this.bodyFontFamily,
    this.margin = const EdgeInsets.fromLTRB(10, 10, 10, 14),
    this.maxWidth = 390,
  });

  final OrderStage stage;
  final String? title, subtitle, eta, etaLabel;
  final VoidCallback? onTap;
  final bool animateIcons;
  final String? headlineFontFamily, bodyFontFamily;
  final EdgeInsetsGeometry margin;
  final double maxWidth;

  @override
  State<LiveOrderCard> createState() => _LiveOrderCardState();
}

class _LiveOrderCardState extends State<LiveOrderCard> {
  bool _pressed = false;

  TextStyle _headline(
    double size,
    double lineHeight,
    Color color, {
    double letterSpacing = 0,
  }) => TextStyle(
    fontFamily: widget.headlineFontFamily,
    fontSize: size,
    fontWeight: FontWeight.w700,
    height: lineHeight / size,
    letterSpacing: letterSpacing,
    color: color,
  );

  TextStyle _body(
    double size,
    double lineHeight,
    Color color, {
    FontWeight weight = FontWeight.w500,
    double letterSpacing = 0,
  }) => TextStyle(
    fontFamily: widget.bodyFontFamily,
    fontSize: size,
    fontWeight: weight,
    height: lineHeight / size,
    letterSpacing: letterSpacing,
    color: color,
  );

  @override
  Widget build(BuildContext context) {
    final s = _styles[widget.stage.index];
    final delivered = widget.stage == OrderStage.delivered;
    final title = widget.title ?? s.title;
    final subtitle = widget.subtitle ?? s.subtitle;
    final eta = widget.eta ?? s.eta;
    final etaLabel = widget.etaLabel ?? (delivered ? 'status' : 'arriving in');
    final moving =
        widget.animateIcons &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    final asset =
        'assets/order_status/${widget.stage.name}.${moving ? 'webp' : 'png'}';
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widget.maxWidth),
        child: Padding(
          padding: widget.margin,
          child: Semantics(
            button: widget.onTap != null,
            label: 'Live order status: $title, $subtitle, $etaLabel $eta',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              onTapDown: widget.onTap == null
                  ? null
                  : (_) => setState(() => _pressed = true),
              onTapUp: widget.onTap == null
                  ? null
                  : (_) => setState(() => _pressed = false),
              onTapCancel: widget.onTap == null
                  ? null
                  : () => setState(() => _pressed = false),
              child: AnimatedScale(
                scale: _pressed ? .985 : 1,
                duration: const Duration(milliseconds: 180),
                curve: const Cubic(.34, 1.56, .64, 1),
                child: Container(
                  constraints: BoxConstraints(minHeight: context.rs(68)),
                  padding: EdgeInsets.fromLTRB(
                    context.rs(12),
                    context.rs(9),
                    context.rs(10),
                    context.rs(9),
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(context.rs(18)),
                    border: Border.all(color: const Color(0x140A2472)),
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
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: context.rs(46),
                        height: context.rs(46),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(context.rs(14)),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [s.backgroundStart, s.backgroundEnd],
                          ),
                          border: Border.all(color: s.border),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x0F0F172A),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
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
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: _headline(
                                      context.font(15),
                                      context.font(20),
                                      const Color(0xFF1B1B20),
                                      letterSpacing: -.15,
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
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _body(
                                context.font(12),
                                context.font(16),
                                const Color(0xFF5C5E69),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (
                                  var i = 0;
                                  i < OrderStage.values.length;
                                  i++
                                ) ...[
                                  if (i > 0) const SizedBox(width: 3),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 250),
                                    height: 3,
                                    width: i == widget.stage.index ? 18 : 10,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      color: i < widget.stage.index
                                          ? const Color(0xFF10B981)
                                          : i == widget.stage.index
                                          ? s.accent
                                          : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                ],
                              ],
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
                          borderRadius: BorderRadius.circular(context.rs(12)),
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
                              style: _body(
                                context.font(11),
                                context.font(14),
                                Colors.white,
                                weight: FontWeight.w600,
                                letterSpacing: -.1,
                              ),
                            ),
                            Text(
                              eta,
                              style: _headline(
                                context.font(13),
                                context.font(16),
                                Colors.white,
                                letterSpacing: -.1,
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
  }
}
