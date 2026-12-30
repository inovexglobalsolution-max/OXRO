import 'package:flutter/material.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/reservation_tracking_screen.dart';
import 'package:oxro/features/dineout/presentation/widgets/dining_ui.dart';

/// Full-screen "My reservations" list — every booking, newest first.
/// Cancelled bookings stay visible with a greyed CANCELLED pill.
class ReservationsScreen extends StatelessWidget {
  const ReservationsScreen({super.key});

  Future<void> _confirmCancel(BuildContext context, Reservation r) async {
    final keep = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel reservation?'),
        content: const Text(
          'Your table will be released and the restaurant notified.',
        ),
        actions: [
          TextButton(
            key: const ValueKey('reservation_list_cancel_keep'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Keep booking'),
          ),
          FilledButton(
            key: const ValueKey('reservation_list_cancel_go'),
            style: FilledButton.styleFrom(
              backgroundColor: OxroColors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (keep != false || !context.mounted) return;
    await ReservationService.cancel(r.id);
    if (!context.mounted) return;
    showOxroSnack(context, 'Reservation cancelled');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('reservations_list'),
      backgroundColor: OxroColors.premiumCream,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: ListenableBuilder(
                listenable: ReservationStore.instance,
                builder: (context, _) {
                  final all = ReservationStore.instance.all;
                  if (all.isEmpty) return _empty(context);
                  return ListView.separated(
                    key: const ValueKey('reservations_list_scroll'),
                    padding: EdgeInsets.fromLTRB(
                      context.padX,
                      8,
                      context.padX,
                      DiningTokens.scrollBottom(context),
                    ),
                    itemCount: all.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _ReservationCard(
                      key: ValueKey('reservation_item_${all[i].id}'),
                      reservation: all[i],
                      onCancel: all[i].isCancelled
                          ? null
                          : () => _confirmCancel(context, all[i]),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(context.padX, 2, context.padX, 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            OxroColors.premiumDeep,
            OxroColors.premiumBurgundy,
            OxroColors.premiumWine,
          ],
        ),
      ),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('reservations_list_back'),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const Expanded(
            child: Text(
              'My Reservations',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) {
    return Center(
      key: const ValueKey('reservations_empty'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.table_restaurant_rounded,
              color: OxroColors.premiumChampagne,
              size: 56,
            ),
            const SizedBox(height: 12),
            const Text(
              'No reservations yet',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: OxroColors.premiumInk,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Book a table and manage everything here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: OxroColors.premiumMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              key: const ValueKey('reservations_empty_cta'),
              onPressed: () => Navigator.of(context).maybePop(),
              style: FilledButton.styleFrom(
                backgroundColor: OxroColors.premiumBurgundy,
                foregroundColor: OxroColors.premiumCream,
                minimumSize: const Size(180, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.table_restaurant_rounded),
              label: const Text(
                'Book a table',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReservationCard extends StatelessWidget {
  const _ReservationCard({
    super.key,
    required this.reservation,
    required this.onCancel,
  });

  final Reservation reservation;
  final VoidCallback? onCancel;

  Widget _imageFor(String url) {
    final fallback = Container(
      width: 72,
      height: 72,
      color: OxroColors.premiumCreamDeep,
      child: const Icon(
        Icons.restaurant,
        color: OxroColors.premiumRose,
        size: 28,
      ),
    );
    if (url.startsWith('http')) {
      return Image.network(
        url,
        width: 72,
        height: 72,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    if (url.isEmpty) return fallback;
    return Image.asset(
      url,
      width: 72,
      height: 72,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = reservation;
    final confirmed = r.isConfirmed;
    final cancelled = r.isCancelled;
    final pillColor = cancelled
        ? const Color(0xFFB91C1C)
        : confirmed
        ? const Color(0xFF2E7D32)
        : const Color(0xFFB45309);
    final pillLabel = cancelled
        ? 'CANCELLED'
        : confirmed
        ? 'CONFIRMED'
        : 'CONFIRMING';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('reservation_item_tap_${r.id}'),
        onTap: () =>
            pushScreen(context, ReservationTrackingScreen(reservation: r)),
        child: Opacity(
          opacity: cancelled ? 0.6 : 1.0,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _imageFor(r.imageUrl),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              r.restaurantName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: OxroColors.premiumInk,
                              ),
                            ),
                          ),
                          Container(
                            key: ValueKey('reservation_item_status_${r.id}'),
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: pillColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              pillLabel,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                                color: pillColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${r.dateLabel} · ${r.slot}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: OxroColors.premiumMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${r.guests} guests',
                        style: const TextStyle(
                          fontSize: 11,
                          color: OxroColors.premiumMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (onCancel != null) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            key: ValueKey('reservation_list_cancel_${r.id}'),
                            onPressed: onCancel,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: OxroColors.red,
                              side: const BorderSide(color: OxroColors.red),
                              minimumSize: const Size(120, 34),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.close_rounded, size: 14),
                            label: const Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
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
        ),
      ),
    );
  }
}
