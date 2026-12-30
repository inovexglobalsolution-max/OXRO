import 'package:flutter/material.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/dineout_screen.dart';
import 'package:oxro/features/dineout/presentation/widgets/dining_ui.dart';

class CancelConfirmedScreen extends StatefulWidget {
  const CancelConfirmedScreen({super.key, required this.reservation});

  final Reservation reservation;

  @override
  State<CancelConfirmedScreen> createState() => _CancelConfirmedScreenState();
}

class _CancelConfirmedScreenState extends State<CancelConfirmedScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _seal;

  @override
  void initState() {
    super.initState();
    _seal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _seal.value = 1;
  }

  @override
  void dispose() {
    _seal.dispose();
    super.dispose();
  }

  void _backHome() {
    Navigator.of(context).pushAndRemoveUntil(
      OxroPageRoute(builder: (_) => const DineoutScreen()),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reservation;
    return Scaffold(
      key: const ValueKey('cancel_confirmed_screen'),
      backgroundColor: DiningTokens.surface,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                context.padX,
                16,
                context.padX,
                DiningTokens.scrollBottom(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${r.restaurantName.toUpperCase()} · ${r.restaurantArea.toUpperCase()}',
                    style: DiningTokens.label(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 40),
                  Center(
                    child: AnimatedBuilder(
                      animation: _seal,
                      builder: (_, _) => SizedBox(
                        width: 110,
                        height: 110,
                        child: CustomPaint(
                          painter: DiningSealPainter(_seal.value),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Reservation Cancelled',
                    textAlign: TextAlign.center,
                    style: DiningTokens.headline(),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your table for ${r.guests} guests on ${r.dateLabel} '
                    'at ${r.slot} has been released.',
                    textAlign: TextAlign.center,
                    style: DiningTokens.body(),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(
                        DiningTokens.radiusXl,
                      ),
                      border: Border.all(color: DiningTokens.outline),
                      boxShadow: DiningTokens.cardShadow,
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'BOOKING REF',
                                    style: DiningTokens.label(),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    r.id,
                                    key: const ValueKey('cancel_confirmed_ref'),
                                    style: DiningTokens.mono(),
                                  ),
                                ],
                              ),
                            ),
                            DiningStatusBadge(
                              label: 'RELEASED',
                              background: DiningTokens.errorContainer,
                              foreground: DiningTokens.onErrorContainer,
                              dot: DiningTokens.error,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const DiningDashedDivider(),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Cancellation Fee',
                                style: DiningTokens.body(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '₹0 (Free)',
                              style: DiningTokens.title(DiningTokens.primary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  DiningPrimaryButton(
                    key: const ValueKey('cancel_confirmed_home'),
                    label: 'Back to Home',
                    trailing: Icons.arrow_forward,
                    onTap: _backHome,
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
