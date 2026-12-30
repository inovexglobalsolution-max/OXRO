import 'package:flutter/material.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/cancel_confirmed_screen.dart';
import 'package:oxro/features/dineout/presentation/widgets/dining_ui.dart';

class CancelReservationScreen extends StatefulWidget {
  const CancelReservationScreen({super.key, required this.reservation});

  final Reservation reservation;

  @override
  State<CancelReservationScreen> createState() =>
      _CancelReservationScreenState();
}

class _CancelReservationScreenState extends State<CancelReservationScreen> {
  static const _reasons = [
    'Change of plans',
    'Booked wrong time',
    'Found another place',
    'Running late',
    'Other',
  ];

  String? _reason;
  bool _busy = false;
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() => _busy = true);
    await ReservationService.cancel(widget.reservation.id);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      OxroPageRoute(
        builder: (_) => CancelConfirmedScreen(reservation: widget.reservation),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reservation;
    return Scaffold(
      key: const ValueKey('cancel_reservation_screen'),
      backgroundColor: DiningTokens.surface,
      appBar: AppBar(
        backgroundColor: DiningTokens.primary,
        foregroundColor: Colors.white,
        title: Text('Cancel Booking', style: DiningTokens.title(Colors.white)),
      ),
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
                  DiningHeader(
                    title: 'Cancel Booking',
                    subtitle: '${r.restaurantName} · ${r.restaurantArea}',
                    badge: 'CONFIRMED',
                    onBack: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(height: 20),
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
                            Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: DiningTokens.errorContainer,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.event_busy_outlined,
                                color: DiningTokens.error,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Table for ${r.guests} guests',
                                    style: DiningTokens.title(),
                                  ),
                                  Text(
                                    '${r.dateLabel} · ${r.slot}',
                                    style: DiningTokens.bodySmall(),
                                  ),
                                ],
                              ),
                            ),
                            DiningStatusBadge(
                              label: 'Free Cancel',
                              background: DiningTokens.surfaceLow,
                              foreground: DiningTokens.primary,
                              dot: DiningTokens.accent,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: DiningMetaTile(
                                icon: Icons.calendar_today_outlined,
                                label: 'DATE',
                                value: r.dateLabel,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DiningMetaTile(
                                icon: Icons.schedule_outlined,
                                label: 'TIME',
                                value: r.slot,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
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
                                    Text(
                                      'BOOKING REF',
                                      style: DiningTokens.label(),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      r.id,
                                      style: DiningTokens.mono(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              Text('₹0 Fee', style: DiningTokens.label()),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Why are you cancelling?',
                          style: DiningTokens.title(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('Optional', style: DiningTokens.label()),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(
                        DiningTokens.radiusXl,
                      ),
                      border: Border.all(color: DiningTokens.outline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final reason in _reasons)
                              DiningChoicePill(
                                key: ValueKey('cancel_reason_$reason'),
                                label: reason,
                                selected: _reason == reason,
                                onTap: () => setState(() => _reason = reason),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text('ADDITIONAL NOTE', style: DiningTokens.label()),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _note,
                          maxLines: 2,
                          style: DiningTokens.body(DiningTokens.onSurface),
                          decoration: InputDecoration(
                            hintText: 'Share a quick note (optional)',
                            hintStyle: DiningTokens.bodySmall(),
                            filled: true,
                            fillColor: DiningTokens.surfaceLow,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: DiningTokens.outline,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: DiningTokens.surfaceLow,
                      borderRadius: BorderRadius.circular(
                        DiningTokens.radiusXl,
                      ),
                      border: Border.all(color: DiningTokens.outline),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 18,
                          color: DiningTokens.accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Cancelling releases your table at '
                            '${r.restaurantName} immediately with zero '
                            'cancellation fee.',
                            style: DiningTokens.bodySmall(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _busy
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: DiningTokens.error,
                          ),
                        )
                      : DiningDestructiveButton(
                          key: const ValueKey('cancel_reservation_confirm'),
                          label: 'Confirm Cancellation',
                          onTap: _confirm,
                        ),
                  const SizedBox(height: 8),
                  DiningSecondaryButton(
                    label: 'Keep My Table',
                    onTap: () => Navigator.of(context).pop(),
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
