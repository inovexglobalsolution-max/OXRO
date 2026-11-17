import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/features/dineout/data/reservation.dart';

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

  @override
  Widget build(BuildContext context) {
    final r = reservation;
    final confirmed = r.isConfirmed;
    return Scaffold(
      key: const ValueKey('reservation_track'),
      backgroundColor: OxroColors.premiumCream,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(context, confirmed),
            Expanded(
              child: ListView(
                key: const ValueKey('reservation_track_scroll'),
                padding: EdgeInsets.fromLTRB(context.padX, 4, context.padX, 24),
                children: [
                  _bookingCard(context, r, confirmed),
                  SizedBox(height: context.rs(12)),
                  _timelineCard(context, r, confirmed),
                  SizedBox(height: context.rs(12)),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      key: const ValueKey('reservation_track_directions'),
                      onPressed: () => _openDirections(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: OxroColors.premiumBurgundy,
                        foregroundColor: OxroColors.premiumCream,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.directions_rounded),
                      label: const Text(
                        'Get Directions',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, bool confirmed) {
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
              color: confirmed
                  ? const Color(0xFF2E7D32).withValues(alpha: 0.85)
                  : const Color(0xFFB45309).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white24),
            ),
            child: Text(
              confirmed ? 'CONFIRMED' : 'CONFIRMING',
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

  Widget _bookingCard(BuildContext context, Reservation r, bool confirmed) {
    return Container(
      key: const ValueKey('reservation_track_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: OxroColors.premiumChampagne),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33D9A84E),
            blurRadius: 22,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  r.imageUrl,
                  width: 76,
                  height: 76,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 76,
                    height: 76,
                    color: OxroColors.premiumCreamDeep,
                    child: const Icon(
                      Icons.restaurant,
                      color: OxroColors.premiumRose,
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
                        border: Border.all(color: OxroColors.premiumChampagne),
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

  Widget _timelineCard(BuildContext context, Reservation r, bool confirmed) {
    const steps = [
      ('Request sent', Icons.send_rounded),
      ('Restaurant confirming', Icons.restaurant_rounded),
      ('Table ready', Icons.table_restaurant_rounded),
    ];
    return Container(
      key: const ValueKey('reservation_track_timeline'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: OxroColors.premiumChampagne),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RESERVATION STATUS',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.4,
              color: OxroColors.premiumMuted,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < steps.length; i++)
            _timelineStep(
              key: ValueKey('reservation_track_step_$i'),
              index: i,
              label: steps[i].$1,
              icon: steps[i].$2,
              state: i == 0
                  ? _StepState.done
                  : i == 1
                  ? (confirmed ? _StepState.done : _StepState.active)
                  : (confirmed ? _StepState.active : _StepState.pending),
              slot: r.slot,
            ),
        ],
      ),
    );
  }

  Widget _timelineStep({
    required Key key,
    required int index,
    required String label,
    required IconData icon,
    required _StepState state,
    required String slot,
  }) {
    final isDone = state == _StepState.done;
    final isActive = state == _StepState.active;
    final gold = OxroColors.gold;
    final muted = OxroColors.premiumChampagne;
    final color = isDone
        ? const Color(0xFF2E7D32)
        : isActive
        ? gold
        : muted;
    final iconChild = state == _StepState.done
        ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
        : Icon(icon, size: 16, color: isActive ? Colors.white : Colors.white54);

    return Container(
      key: key,
      padding: EdgeInsets.fromLTRB(0, index == 0 ? 0 : 10, 0, 10),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: isActive ? OxroColors.goldSoft : Colors.transparent,
                width: isActive ? 2 : 0,
              ),
              boxShadow: isActive
                  ? const [
                      BoxShadow(
                        color: Color(0x88D9A84E),
                        blurRadius: 10,
                        offset: Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: iconChild,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isDone || isActive
                        ? FontWeight.w800
                        : FontWeight.w600,
                    color: isDone || isActive
                        ? OxroColors.premiumInk
                        : OxroColors.premiumMuted,
                  ),
                ),
                if (index == 0)
                  const Text(
                    'Just now',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: OxroColors.premiumMuted,
                    ),
                  )
                else if (index == 2 && isActive)
                  Text(
                    'See you at $slot',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: OxroColors.premiumMuted,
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

enum _StepState { done, active, pending }
