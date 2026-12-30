import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/features/dineout/data/dineout_repo.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/reservation_tracking_screen.dart';
import 'package:oxro/features/dineout/presentation/widgets/dining_ui.dart';

class ReservationSuccessScreen extends StatefulWidget {
  const ReservationSuccessScreen({super.key, required this.reservation});

  final Reservation reservation;

  @override
  State<ReservationSuccessScreen> createState() =>
      _ReservationSuccessScreenState();
}

class _ReservationSuccessScreenState extends State<ReservationSuccessScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _sealProgress;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  bool _copied = false;
  bool _added = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..forward();
    _sealProgress = CurvedAnimation(
      parent: _c,
      curve: const Interval(0, 0.55, curve: Curves.easeOutCubic),
    );
    _fade = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.35, 0.75, curve: Curves.easeOutCubic),
    );
    _slide = Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _c,
            curve: const Interval(0.35, 0.8, curve: Curves.easeOutCubic),
          ),
        );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _openTracking() {
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      OxroPageRoute(
        builder: (_) =>
            ReservationTrackingScreen(reservation: widget.reservation),
      ),
      (route) => route.isFirst,
    );
  }

  Future<void> _copyRef() async {
    await Clipboard.setData(ClipboardData(text: widget.reservation.id));
    if (!mounted) return;
    setState(() => _copied = true);
    Future<void>.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reservation;
    final short = context.isShortScreen;
    final tickSize = short ? 64.0 : 96.0;
    final heroH = short ? 48.0 : 112.0;
    return Scaffold(
      key: const ValueKey('reservation_success_screen'),
      backgroundColor: DiningTokens.surface,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    context.padX,
                    short ? 44 : 52,
                    context.padX,
                    DiningTokens.scrollBottom(context),
                  ),
                  child: FadeTransition(
                    opacity: _fade,
                    child: SlideTransition(
                      position: _slide,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: AnimatedBuilder(
                              key: const ValueKey('reservation_success_tick'),
                              animation: _c,
                              builder: (_, _) => SizedBox(
                                width: tickSize,
                                height: tickSize,
                                child: CustomPaint(
                                  painter: DiningSealPainter(
                                    _sealProgress.value,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: short ? 4 : 12),
                          Center(child: DiningStatusBadge(label: 'CONFIRMED')),
                          SizedBox(height: short ? 4 : 10),
                          Text(
                            'TABLE BOOKED!',
                            key: const ValueKey('reservation_success_title'),
                            textAlign: TextAlign.center,
                            style: DiningTokens.display(
                              DiningTokens.primary,
                            ).copyWith(fontSize: short ? 24 : 28),
                          ),
                          SizedBox(height: short ? 2 : 6),
                          Text(
                            'Your spot is saved at ${r.restaurantName}',
                            key: const ValueKey('reservation_success_name'),
                            textAlign: TextAlign.center,
                            style: DiningTokens.body(),
                          ),
                          SizedBox(height: short ? 6 : 16),
                          _passCard(context, r, heroH: heroH),
                          SizedBox(height: short ? 8 : 16),
                          DiningPrimaryButton(
                            key: const ValueKey('reservation_view_track'),
                            label: 'View Reservation',
                            trailing: Icons.arrow_forward,
                            onTap: _openTracking,
                          ),
                          Center(
                            child: TextButton.icon(
                              onPressed: () => setState(() => _added = !_added),
                              icon: Icon(
                                _added
                                    ? Icons.event_available
                                    : Icons.calendar_today_outlined,
                                size: 15,
                              ),
                              label: Text(
                                _added
                                    ? 'Added to Calendar'
                                    : 'Add to Calendar',
                                style: DiningTokens.label(DiningTokens.primary),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: context.padX,
              child: Material(
                key: const ValueKey('reservation_success_back'),
                color: DiningTokens.surfaceLowest,
                shape: const CircleBorder(
                  side: BorderSide(color: DiningTokens.outline),
                ),
                child: InkWell(
                  onTap: () => Navigator.of(context).maybePop(),
                  customBorder: const CircleBorder(),
                  child: const SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      Icons.arrow_back,
                      size: 18,
                      color: DiningTokens.primary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _passCard(
    BuildContext context,
    Reservation r, {
    required double heroH,
  }) {
    final cuisine = DineoutRepo.byId(r.restaurantId)?.cuisineLabel ?? '';
    return Container(
      key: const ValueKey('reservation_success_card'),
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: DiningTokens.surfaceLowest,
        borderRadius: BorderRadius.circular(DiningTokens.radiusXl),
        border: Border.all(color: DiningTokens.outline),
        boxShadow: DiningTokens.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: heroH,
            child: Image.asset(
              DiningTokens.heroFor(r.restaurantId),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: DiningTokens.surfaceLow,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.restaurant,
                  size: 34,
                  color: DiningTokens.primary,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.restaurantName,
                            key: const ValueKey(
                              'reservation_success_restaurant',
                            ),
                            style: DiningTokens.headline(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            cuisine,
                            style: DiningTokens.bodySmall(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: DiningTokens.accent,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '${r.restaurantArea} · ${r.distanceLabel}',
                                  style: DiningTokens.bodySmall(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: DiningTokens.primary,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star,
                            size: 13,
                            color: DiningTokens.accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            DineoutRepo.byId(
                                  r.restaurantId,
                                )?.rating.toStringAsFixed(1) ??
                                '4.6',
                            style: DiningTokens.label(Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final narrow = constraints.maxWidth < 400;
                    final width = narrow
                        ? (constraints.maxWidth - 8) / 2
                        : (constraints.maxWidth - 24) / 4;
                    return Wrap(
                      spacing: narrow ? 8 : 8,
                      runSpacing: 8,
                      children: [
                        SizedBox(
                          width: width,
                          child: DiningMetaTile(
                            key: const ValueKey('reservation_success_guests'),
                            icon: Icons.group_outlined,
                            label: 'PARTY',
                            value: '${r.guests} guests',
                            compact: true,
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: DiningMetaTile(
                            key: const ValueKey('reservation_success_date'),
                            icon: Icons.calendar_today_outlined,
                            label: 'DATE',
                            value: r.dateLabel,
                            compact: true,
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: DiningMetaTile(
                            key: const ValueKey('reservation_success_slot'),
                            icon: Icons.schedule_outlined,
                            label: 'TIME',
                            value: r.slot,
                            compact: true,
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: const DiningMetaTile(
                            icon: Icons.payments_outlined,
                            label: 'FEE',
                            value: '₹0',
                            compact: true,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                const DiningDashedDivider(),
                const SizedBox(height: 10),
                InkWell(
                  onTap: _copyRef,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: DiningTokens.surfaceLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: DiningTokens.outline),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('BOOKING REF', style: DiningTokens.label()),
                              const SizedBox(height: 2),
                              Text(
                                'Booking ref: ${r.id}',
                                key: const ValueKey('reservation_success_ref'),
                                style: DiningTokens.mono(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: DiningTokens.outline),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _copied ? Icons.check : Icons.copy,
                                size: 14,
                                color: DiningTokens.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _copied ? 'Copied' : 'Copy',
                                style: DiningTokens.label(DiningTokens.primary),
                              ),
                            ],
                          ),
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
    );
  }
}
