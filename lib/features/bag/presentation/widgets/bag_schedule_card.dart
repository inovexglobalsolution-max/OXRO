import 'package:flutter/material.dart';

import 'package:oxro/features/bag/presentation/bag_style.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/home/presentation/widgets/schedule_sheet.dart';

/// Premium, animated whole-bag schedule box (per-dish chips removed).
/// User picks one delivery slot for the complete meal via schedule_sheet.
class BagScheduleCard extends StatefulWidget {
  const BagScheduleCard({
    super.key,
    this.schedule,
    this.referenceStyle = false,
  });

  /// Whole-bag delivery slot; null = not yet scheduled.
  final DeliverySchedule? schedule;

  /// Checkout uses the reference row-tile look; Bag keeps the compact tile.
  final bool referenceStyle;

  @override
  State<BagScheduleCard> createState() => _BagScheduleCardState();
}

class _BagScheduleCardState extends State<BagScheduleCard>
    with TickerProviderStateMixin {
  late final AnimationController _entrance;
  late final AnimationController _pulse;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    // Static end state until didChangeDependencies can read MediaQuery.
    _entrance.value = 1.0;
    _pulse.value = 0.5;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _entrance.value = 1.0;
      _pulse.value = 0.5;
    } else {
      _entrance.forward();
      _pulse.repeat(reverse: true);
    }
  }

  Future<void> _clearSchedule() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel scheduled time?'),
        content: const Text('Your meal will be delivered as soon as possible.'),
        actions: [
          TextButton(
            key: const ValueKey('bag_schedule_clear_keep'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep schedule'),
          ),
          FilledButton(
            key: const ValueKey('bag_schedule_clear_go'),
            style: FilledButton.styleFrom(
              backgroundColor: BagStyle.rose,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancel schedule'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    CartStore.instance.setBagSchedule(null);
    showOxroSnack(context, 'Delivery time cancelled');
  }

  @override
  void dispose() {
    _entrance.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final s = widget.schedule;
    final ref = widget.referenceStyle;

    final label = s?.chipLabel ?? 'Schedule time';

    return FadeTransition(
      opacity: _entrance.drive(CurveTween(curve: Curves.easeOutCubic)),
      child: SlideTransition(
        position: _entrance.drive(
          Tween(
            begin: const Offset(0, 0.18),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () async {
              final picked = await showScheduleSheet(context, initial: s);
              if (picked != null && context.mounted) {
                CartStore.instance.setBagSchedule(picked);
              }
            },
            borderRadius: BorderRadius.circular(18),
            child: Container(
              key: const ValueKey('bag_schedule_card'),
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: context.rs(ref ? 12 : 10),
                vertical: context.rs(ref ? 12 : 6),
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: ref
                      ? const Color(0xFFADC6FF).withValues(alpha: 0.6)
                      : BagStyle.lineSoft,
                ),
                boxShadow: ref
                    ? const [
                        BoxShadow(
                          color: Color(0x10002E69),
                          blurRadius: 24,
                          spreadRadius: -8,
                          offset: Offset(0, 8),
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: BagStyle.navy950.withValues(alpha: 0.07),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: context.rs(ref ? 36 : 22),
                    height: context.rs(ref ? 36 : 22),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: ref ? const Color(0xFFECF0FF) : BagStyle.navy50,
                      shape: ref ? BoxShape.circle : BoxShape.rectangle,
                      borderRadius: ref ? null : BorderRadius.circular(7),
                      border: ref ? null : Border.all(color: BagStyle.navy200),
                    ),
                    child: AnimatedBuilder(
                      animation: _pulse,
                      builder: (_, child) {
                        final scale = reduce ? 1.0 : 0.92 + 0.08 * _pulse.value;
                        final turn = reduce ? 0.0 : _pulse.value / 12;
                        return Transform.rotate(
                          angle: turn,
                          child: Transform.scale(scale: scale, child: child),
                        );
                      },
                      child: Icon(
                        Icons.schedule_outlined,
                        size: ref ? 19 : 13,
                        color: ref ? const Color(0xFF0051AF) : BagStyle.navy700,
                      ),
                    ),
                  ),
                  SizedBox(width: context.rs(ref ? 10 : 12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Meal Delivery Time',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ref
                              ? const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  color: Color(0xFF59413A),
                                )
                              : const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: BagStyle.ink,
                                  letterSpacing: 0.4,
                                ),
                        ),
                        const SizedBox(height: 2),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeIn,
                          transitionBuilder: (child, anim) =>
                              ScaleTransition(scale: anim, child: child),
                          child: Text(
                            label,
                            key: ValueKey('bag_schedule_time_$label'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ref
                                ? const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF002E69),
                                  )
                                : const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    color: BagStyle.navy700,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 0),
                        Text(
                          'Complete your meal · Tap to set delivery time',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ref
                              ? const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  color: Color(0xFF59413A),
                                )
                              : TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w600,
                                  color: BagStyle.slate500,
                                ),
                        ),
                      ],
                    ),
                  ),
                  if (s != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Semantics(
                        button: true,
                        label: 'Cancel scheduled time',
                        child: GestureDetector(
                          key: const ValueKey('bag_schedule_clear'),
                          behavior: HitTestBehavior.opaque,
                          onTap: _clearSchedule,
                          child: Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: BagStyle.rose.withValues(alpha: 0.10),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: BagStyle.rose.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 13,
                              color: BagStyle.rose,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (ref)
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: Icon(
                        Icons.chevron_right,
                        color: Color(0xFF002E69),
                        size: 20,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
