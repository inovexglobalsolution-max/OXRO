import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/reservation_tracking_screen.dart';

/// Full-screen celebration after a table is booked.
///
/// Tap-to-continue (no auto-advance) — the customer reviews the booking
/// summary, then moves to the reservation tracker.
class ReservationSuccessScreen extends StatefulWidget {
  const ReservationSuccessScreen({super.key, required this.reservation});

  final Reservation reservation;

  @override
  State<ReservationSuccessScreen> createState() =>
      _ReservationSuccessScreenState();
}

class _ReservationSuccessScreenState extends State<ReservationSuccessScreen>
    with TickerProviderStateMixin {
  late final AnimationController _c;
  late final AnimationController _ambient;
  late final Animation<double> _pop;
  late final Animation<double> _ring1;
  late final Animation<double> _ring2;
  late final Animation<double> _tick;
  late final Animation<double> _confetti;
  late final Animation<double> _confetti2;
  late final Animation<double> _text;
  late final Animation<double> _shine;
  late final Animation<Offset> _btnSlide;

  static const _confettiColors = [
    OxroColors.orangeTop,
    OxroColors.gold,
    OxroColors.royalBlue,
    OxroColors.premiumChampagne,
    Colors.white,
  ];

  bool _reduceChecked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduceChecked) return;
    _reduceChecked = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _ambient.value = 0.5;
    } else {
      _ambient.repeat(reverse: true);
    }
  }

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..forward();
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
    _pop = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.0, 0.45, curve: Curves.elasticOut),
    );
    _ring1 = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.1, 0.7, curve: Curves.easeOut),
    );
    _ring2 = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.25, 0.85, curve: Curves.easeOut),
    );
    _tick = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.35, 0.7, curve: Curves.easeOutCubic),
    );
    _confetti = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.3, 0.9, curve: Curves.easeOut),
    );
    _confetti2 = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.5, 1.0, curve: Curves.easeOut),
    );
    _shine = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.7, 1.0, curve: Curves.easeOut),
    );
    _text = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.5, 0.8, curve: Curves.easeOutCubic),
    );
    _btnSlide = Tween<Offset>(begin: const Offset(0, 0.6), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _c,
            curve: const Interval(0.6, 0.9, curve: Curves.easeOutCubic),
          ),
        );
  }

  void _openTracking() {
    if (!mounted) return;
    // Keep only the app root + tracker: back from the tracker must not
    // land on this celebration or the dineout flow.
    Navigator.of(context).pushAndRemoveUntil(
      OxroPageRoute(
        builder: (_) =>
            ReservationTrackingScreen(reservation: widget.reservation),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  void dispose() {
    _c.dispose();
    _ambient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reservation;
    return Scaffold(
      backgroundColor: OxroColors.premiumCream,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _ambient,
                builder: (context, _) =>
                    CustomPaint(painter: _ReservationBgPainter(_ambient.value)),
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(context.padX + 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      key: const ValueKey('reservation_success_tick'),
                      animation: _c,
                      builder: (context, _) {
                        final circle = context.rs(64);
                        return SizedBox(
                          width: circle + 64,
                          height: circle + 64,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: circle + 44,
                                height: circle + 44,
                                decoration: BoxDecoration(
                                  color: OxroColors.royalBlue.withValues(
                                    alpha: 0.08,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              _ring(
                                circle + 30 + 70 * _ring1.value,
                                1 - _ring1.value,
                                OxroColors.royalBlue,
                              ),
                              _ring(
                                circle + 30 + 70 * _ring2.value,
                                1 - _ring2.value,
                                OxroColors.orangeTop,
                              ),
                              for (var i = 0; i < 22; i++)
                                _dot(i, _confetti.value, wide: true),
                              for (var i = 0; i < 10; i++)
                                _dot(
                                  i + 100,
                                  _confetti2.value * 0.9,
                                  wide: false,
                                ),
                              Transform.scale(
                                scale: _pop.value.clamp(0.01, 1.4),
                                child: Container(
                                  width: circle,
                                  height: circle,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        OxroColors.orangeBottom,
                                        OxroColors.orangeTop,
                                        OxroColors.orangeDark,
                                      ],
                                      stops: [0.0, 0.55, 1.0],
                                    ),
                                    border: Border.all(
                                      color: OxroColors.royalBlue,
                                      width: 2.5,
                                    ),
                                  ),
                                ),
                              ),
                              CustomPaint(
                                size: Size.square(context.rs(48)),
                                painter: _CheckPainter(_tick.value),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    FadeTransition(
                      opacity: _text,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.4),
                          end: Offset.zero,
                        ).animate(_text),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'TABLE BOOKED!',
                              key: ValueKey('reservation_success_title'),
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.4,
                                color: OxroColors.royalBlue,
                              ),
                            ),
                            const SizedBox(height: 4),
                            AnimatedBuilder(
                              animation: _text,
                              builder: (context, _) => Container(
                                height: 4,
                                width: 64 * _text.value,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      OxroColors.orangeTop,
                                      OxroColors.royalBlue,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Your spot is saved at ${r.restaurantName}',
                              key: const ValueKey('reservation_success_name'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF4B5563),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SlideTransition(
                      position: _btnSlide,
                      child: FadeTransition(
                        opacity: _text,
                        child: _bookingCard(context, r),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SlideTransition(
                      position: _btnSlide,
                      child: FadeTransition(
                        opacity: _text,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ShineBtn(
                              key: const ValueKey('reservation_view_track'),
                              label: 'View Reservation',
                              shine: _shine,
                              onTap: _openTracking,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bookingCard(BuildContext context, Reservation r) {
    return Container(
      key: const ValueKey('reservation_success_card'),
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 360),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFE0B2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  r.imageUrl,
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 44,
                    height: 44,
                    color: OxroColors.premiumCreamDeep,
                    child: const Icon(
                      Icons.restaurant,
                      color: OxroColors.premiumRose,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.restaurantName,
                      key: const ValueKey('reservation_success_restaurant'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                        color: OxroColors.royalBlue,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      r.restaurantArea,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF6B7280),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _factCell(
                context,
                icon: Icons.groups_rounded,
                value: '${r.guests} guests',
                label: 'Party',
                tileKey: const ValueKey('reservation_success_guests'),
              ),
              _factCell(
                context,
                icon: Icons.calendar_today_rounded,
                value: r.dateLabel,
                label: 'Date',
                tileKey: const ValueKey('reservation_success_date'),
              ),
              _factCell(
                context,
                icon: Icons.schedule_rounded,
                value: r.slot,
                label: 'Time',
                tileKey: const ValueKey('reservation_success_slot'),
              ),
              _factCell(
                context,
                icon: Icons.payments_outlined,
                value: '₹0',
                label: 'Fee',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: OxroColors.orangeTop.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.tag_rounded,
                  size: 12,
                  color: OxroColors.orangeDark,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Booking ref: ${r.id}',
                    key: const ValueKey('reservation_success_ref'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: OxroColors.royalBlue,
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

  Widget _factCell(
    BuildContext context, {
    required IconData icon,
    required String value,
    required String label,
    Key? tileKey,
  }) {
    return Expanded(
      child: Column(
        key: tileKey,
        children: [
          Icon(icon, size: 17, color: OxroColors.royalBlue),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
              color: OxroColors.royalBlue,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              color: Color(0xFF6B7280),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ring(double size, double opacity, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: 0.55 * opacity),
          width: 3,
        ),
      ),
    );
  }

  Widget _dot(int i, double t, {required bool wide}) {
    final seed = i * 0.37;
    final angle = seed * math.pi * 2;
    final distance = (wide ? 44.0 : 26.0) + 40 * t;
    final dx = math.cos(angle) * distance;
    final dy = math.sin(angle) * distance * 0.9 - 12 * t;
    final size = (wide ? 6.0 : 4.0) * (1 - 0.35 * t);
    return Positioned(
      left: 84 + dx - size / 2,
      top: 84 + dy - size / 2,
      child: Opacity(
        opacity: 1 - t * 0.9,
        child: Transform.rotate(
          angle: seed * 4,
          child: Container(
            width: size,
            height: size * 0.7,
            decoration: BoxDecoration(
              color: _confettiColors[i % _confettiColors.length],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShineBtn extends StatelessWidget {
  const _ShineBtn({
    super.key,
    required this.label,
    required this.shine,
    required this.onTap,
  });

  final String label;
  final Animation<double> shine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              OxroColors.orangeTop,
              OxroColors.orangeBottom,
              OxroColors.royalBlue,
            ],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Stack(
              children: [
                AnimatedBuilder(
                  animation: shine,
                  builder: (context, _) {
                    final sweep = shine.value;
                    if (sweep <= 0) return const SizedBox.shrink();
                    return Align(
                      alignment: Alignment(-1.4 + 2.8 * sweep, 0),
                      child: SizedBox(
                        width: 60,
                        height: double.infinity,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Colors.transparent,
                                Colors.white54,
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                Center(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.6,
                    ),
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

class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final p1 = Offset(size.width * 0.16, size.height * 0.52);
    final p2 = Offset(size.width * 0.40, size.height * 0.74);
    final p3 = Offset(size.width * 0.86, size.height * 0.22);

    final path = Path()..moveTo(p1.dx, p1.dy);
    if (t <= 0.45) {
      final k = (t / 0.45).clamp(0.0, 1.0);
      final pt = Offset.lerp(p1, p2, k)!;
      path.lineTo(pt.dx, pt.dy);
    } else {
      path.lineTo(p2.dx, p2.dy);
      final k = ((t - 0.45) / 0.55).clamp(0.0, 1.0);
      final pt = Offset.lerp(p2, p3, k)!;
      path.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CheckPainter old) => old.t != t;
}

class _ReservationBgPainter extends CustomPainter {
  const _ReservationBgPainter(this.t);

  final double t;

  static const _sparkles = [
    Offset(0.10, 0.18),
    Offset(0.22, 0.40),
    Offset(0.32, 0.10),
    Offset(0.70, 0.14),
    Offset(0.86, 0.32),
    Offset(0.92, 0.56),
    Offset(0.12, 0.74),
    Offset(0.80, 0.70),
    Offset(0.28, 0.86),
    Offset(0.66, 0.88),
    Offset(0.47, 0.07),
    Offset(0.56, 0.94),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t2 = t * math.pi * 2;

    // Warm ivory base into soft champagne — no dark vignette.
    final bg = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFBF5), Color(0xFFFFF3E2)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bg);

    // Soft orange glow radiating from the tick position.
    final glow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.55),
        radius: 0.85,
        colors: [
          OxroColors.orangeTop.withValues(alpha: 0.22),
          OxroColors.orangeTop.withValues(alpha: 0.06),
          OxroColors.orangeTop.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, glow);

    // Subtle navy sparkle dust — faint, never darken edges.
    for (var i = 0; i < _sparkles.length; i++) {
      final s = _sparkles[i];
      final phase = (t2 + i * 0.7).clamp(0.0, math.pi * 2);
      final tw = ((math.sin(phase) + 1) / 2) * 0.8 + 0.2;
      final paint = Paint()
        ..color = OxroColors.royalBlue.withValues(alpha: tw * 0.45)
        ..strokeWidth = 1.4;
      final cx = s.dx * w;
      final cy = s.dy * h;
      final len = 2.6 + 3.0 * tw;
      canvas.drawLine(Offset(cx - len, cy), Offset(cx + len, cy), paint);
      canvas.drawLine(Offset(cx, cy - len), Offset(cx, cy + len), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ReservationBgPainter old) => old.t != t;
}
