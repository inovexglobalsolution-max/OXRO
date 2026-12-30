import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/features/dineout/data/dining_requests.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/cancel_reservation_screen.dart';
import 'package:oxro/features/dineout/presentation/screens/menu_requests_screen.dart';
import 'package:oxro/features/dineout/presentation/widgets/dining_ui.dart';

/// Reservation tracker — where the booking lives while it happens.
/// Premium cream/burgundy look; no order/delivery semantics.
class ReservationTrackingScreen extends StatelessWidget {
  const ReservationTrackingScreen({super.key, required this.reservation});

  final Reservation reservation;

  Future<void> _openDirections(BuildContext context) async {
    final query = Uri.encodeComponent(
      '${reservation.restaurantName} ${reservation.restaurantArea}',
    );
    final uri = Uri.parse('https://www.google.com/maps/search/$query');
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        showOxroSnack(context, 'Could not open Maps');
      }
    } catch (_) {
      if (context.mounted) showOxroSnack(context, 'Could not open Maps');
    }
  }

  void _openMenu(BuildContext context, Reservation r) {
    Navigator.of(
      context,
    ).push(OxroPageRoute(builder: (_) => MenuRequestsScreen(reservation: r)));
  }

  void _openCancel(BuildContext context, Reservation r) {
    Navigator.of(context).push(
      OxroPageRoute(builder: (_) => CancelReservationScreen(reservation: r)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ReservationStore.instance,
      builder: (context, _) {
        final stored = ReservationStore.instance.all;
        final live = stored.any((x) => x.id == reservation.id)
            ? stored.firstWhere((x) => x.id == reservation.id)
            : reservation;
        final r = live;
        final confirmed = r.isConfirmed;
        final cancelled = r.isCancelled;
        return Scaffold(
          key: const ValueKey('reservation_track'),
          backgroundColor: DiningTokens.surface,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _header(context, confirmed, cancelled),
                Expanded(
                  child: ListView(
                    key: const ValueKey('reservation_track_scroll'),
                    padding: EdgeInsets.fromLTRB(
                      context.padX,
                      4,
                      context.padX,
                      DiningTokens.scrollBottom(context),
                    ),
                    children: [
                      _bookingCard(context, r),
                      SizedBox(height: context.rs(12)),
                      _statusStrip(confirmed, cancelled),
                      if (cancelled) ...[
                        const SizedBox(height: 12),
                        _cancelledBanner(),
                      ],
                      if (cancelled) ...[
                        const SizedBox(height: 12),
                        _venueCard(context, r),
                        const SizedBox(height: 12),
                        _guestCard(r),
                        const SizedBox(height: 12),
                        DiningSecondaryButton(
                          key: const ValueKey('booking_details_menu'),
                          label: 'Menu & Special Requests',
                          leading: Icons.restaurant_menu,
                          onTap: () => _openMenu(context, r),
                        ),
                      ] else ...[
                        const SizedBox(height: 12),
                        _venueCard(context, r),
                        const SizedBox(height: 12),
                        _guestCard(r),
                        const SizedBox(height: 12),
                        DiningSecondaryButton(
                          key: const ValueKey('booking_details_menu'),
                          label: 'Menu & Special Requests',
                          leading: Icons.restaurant_menu,
                          onTap: () => _openMenu(context, r),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: TextButton(
                            key: const ValueKey(
                              'reservation_cancel_with_reason',
                            ),
                            onPressed: () => _openCancel(context, r),
                            child: Text(
                              'Cancel Booking with Reason',
                              style: DiningTokens.label(DiningTokens.error),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _guestCard(Reservation r) {
    const options = ['Garden Verandah', 'Indoor AC', "Chef's Counter"];
    return Container(
      key: const ValueKey('booking_details_guest_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(DiningTokens.radiusXl),
        border: Border.all(color: DiningTokens.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Guest Management', style: DiningTokens.title()),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: DiningTokens.primary,
                  shape: BoxShape.circle,
                ),
                child: Text('GU', style: DiningTokens.label(Colors.white)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Guest User', style: DiningTokens.title()),
                    Text('Primary guest', style: DiningTokens.bodySmall()),
                  ],
                ),
              ),
              DiningInfoPill(
                icon: Icons.group_outlined,
                label: '${r.guests} guests',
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Party Size', style: DiningTokens.title()),
                    Text(
                      'Confirmed from booking',
                      style: DiningTokens.bodySmall(),
                    ),
                  ],
                ),
              ),
              DiningInfoPill(
                icon: Icons.group_outlined,
                label: '${r.guests} guests',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('SEATING PREFERENCE', style: DiningTokens.label()),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: DiningRequestStore.instance,
            builder: (context, _) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in options)
                  DiningChoicePill(
                    label: option,
                    selected: DiningRequestStore.instance.seating == option,
                    onTap: () => DiningRequestStore.instance.setSeating(option),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _venueCard(BuildContext context, Reservation r) {
    return Container(
      key: const ValueKey('booking_details_venue'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(DiningTokens.radiusXl),
        border: Border.all(color: DiningTokens.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 20,
                color: DiningTokens.accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${r.restaurantArea}, Chennai',
                      style: DiningTokens.title(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Valet parking available',
                      style: DiningTokens.bodySmall(),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DiningSecondaryButton(
                  key: const ValueKey('reservation_track_directions'),
                  label: 'Directions',
                  leading: Icons.directions_outlined,
                  onTap: () => _openDirections(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DiningSecondaryButton(
                  label: 'Call Host',
                  leading: Icons.call_outlined,
                  onTap: () =>
                      showOxroSnack(context, 'Calling ${r.restaurantName}'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cancelledBanner() {
    return Container(
      key: const ValueKey('reservation_track_cancelled'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: OxroColors.red.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cancel_outlined, color: OxroColors.red, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'This reservation was cancelled. Your table will not be held.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: OxroColors.red,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, bool confirmed, bool cancelled) {
    return Container(
      padding: EdgeInsets.fromLTRB(context.padX, 2, context.padX, 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            DiningTokens.primary,
            DiningTokens.primaryContainer,
            DiningTokens.primary,
          ],
        ),
      ),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('reservation_track_back'),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const Expanded(
            child: Text(
              'Reservation',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
          ),
          Container(
            key: const ValueKey('reservation_track_status'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: cancelled
                  ? OxroColors.red.withValues(alpha: 0.85)
                  : confirmed
                  ? const Color(0xFF2E7D32).withValues(alpha: 0.85)
                  : const Color(0xFFB45309).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white24),
            ),
            child: Text(
              cancelled
                  ? 'CANCELLED'
                  : confirmed
                  ? 'CONFIRMED'
                  : 'CONFIRMING',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookingCard(BuildContext context, Reservation r) {
    return Opacity(
      opacity: r.isCancelled ? 0.55 : 1.0,
      child: Container(
        key: const ValueKey('reservation_track_card'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(DiningTokens.radiusXl),
          border: Border.all(color: DiningTokens.outline),
          boxShadow: DiningTokens.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    DiningTokens.heroFor(r.restaurantId),
                    width: 76,
                    height: 76,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 76,
                      height: 76,
                      color: DiningTokens.surfaceLow,
                      child: const Icon(
                        Icons.restaurant,
                        color: DiningTokens.primary,
                        size: 30,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.restaurantName,
                        key: const ValueKey('reservation_track_name'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: OxroColors.premiumInk,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${r.restaurantArea} · ${r.distanceLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: OxroColors.premiumMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: OxroColors.premiumCream,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: OxroColors.premiumChampagne,
                          ),
                        ),
                        child: Text(
                          'REF ${r.id}',
                          key: const ValueKey('reservation_track_ref'),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: OxroColors.premiumInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(height: 1, color: OxroColors.premiumChampagne),
            const SizedBox(height: 10),
            Row(
              children: [
                _fact(
                  context,
                  icon: Icons.groups_rounded,
                  value: '${r.guests} guests',
                  label: 'Party size',
                  tileKey: const ValueKey('reservation_track_guests'),
                ),
                _fact(
                  context,
                  icon: Icons.calendar_today_rounded,
                  value: r.dateLabel,
                  label: 'Date',
                  tileKey: const ValueKey('reservation_track_date'),
                ),
                _fact(
                  context,
                  icon: Icons.schedule_rounded,
                  value: r.slot,
                  label: 'Time',
                  tileKey: const ValueKey('reservation_track_slot'),
                ),
                _fact(
                  context,
                  icon: Icons.payments_outlined,
                  value: '₹0',
                  label: 'Fee',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _fact(
    BuildContext context, {
    required IconData icon,
    required String value,
    required String label,
    Key? tileKey,
  }) {
    return Expanded(
      child: Container(
        key: tileKey,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Icon(icon, color: OxroColors.premiumRose, size: 18),
            const SizedBox(height: 3),
            Text(
              value,
              maxLines: 1,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: OxroColors.premiumInk,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: OxroColors.premiumMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusStrip(bool confirmed, bool cancelled) {
    const labels = [
      ('Request sent', Icons.send_rounded),
      ('Restaurant confirming', Icons.restaurant_rounded),
      ('Table ready', Icons.table_restaurant_rounded),
    ];
    return Container(
      key: const ValueKey('reservation_track_timeline'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(DiningTokens.radiusXl),
        border: Border.all(color: DiningTokens.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('RESERVATION STATUS', style: DiningTokens.label()),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: i == labels.length - 1 ? 0 : 6,
                    ),
                    child: _statusStep(
                      key: ValueKey('reservation_track_step_$i'),
                      label: labels[i].$1,
                      icon: labels[i].$2,
                      done: !cancelled && (i == 0 || (i == 1 && confirmed)),
                      active:
                          !cancelled &&
                          ((i == 1 && !confirmed) || (i == 2 && confirmed)),
                      cancelled: cancelled,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusStep({
    required Key key,
    required String label,
    required IconData icon,
    required bool done,
    required bool active,
    required bool cancelled,
  }) {
    const green = Color(0xFF15803D);
    const amber = Color(0xFFF59E0B);
    const red = Color(0xFFB91C1C);
    final color = cancelled
        ? red
        : done
        ? green
        : active
        ? amber
        : DiningTokens.outline;
    final glyph = cancelled
        ? Icons.close_rounded
        : done
        ? Icons.check_rounded
        : icon;
    final textColor = cancelled
        ? DiningTokens.error
        : done || active
        ? DiningTokens.onSurface
        : DiningTokens.onSurfaceVariant;
    return Container(
      key: key,
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(glyph, size: 12, color: Colors.white),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: DiningTokens.bodySmall(textColor).copyWith(
                fontWeight: done || active ? FontWeight.w700 : FontWeight.w500,
                decoration: cancelled ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
