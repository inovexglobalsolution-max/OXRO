import 'dart:math' as math;

import 'package:flutter/material.dart';

class DiningTokens {
  /// Bottom padding for scrollable dineout screens: keeps last content/button
  /// tappable above system nav/gesture bars, with extra scroll-past room.
  static double scrollBottom(BuildContext context) =>
      math.max(24, MediaQuery.viewPaddingOf(context).bottom + 16);
  static const primary = Color(0xFF002154);
  static const primaryContainer = Color(0xFF0A367A);
  static const accent = Color(0xFFD97707);
  static const surface = Color(0xFFFAF8FF);
  static const surfaceLowest = Colors.white;
  static const surfaceLow = Color(0xFFF4F3F9);
  static const outline = Color(0xFFC4C6D2);
  static const onSurface = Color(0xFF1A1B20);
  static const onSurfaceVariant = Color(0xFF434651);
  static const error = Color(0xFFBA1A1A);
  static const errorContainer = Color(0xFFFFDAD6);
  static const onErrorContainer = Color(0xFF93000A);
  static const radius = 16.0;
  static const radiusXl = 24.0;
  static const cardShadow = [
    BoxShadow(
      color: Color(0x1A002154),
      blurRadius: 34,
      spreadRadius: -10,
      offset: Offset(0, 14),
    ),
  ];

  static TextStyle display([Color color = onSurface]) => TextStyle(
    fontFamily: 'Epilogue',
    fontSize: 26,
    height: 1.2,
    letterSpacing: -0.35,
    fontWeight: FontWeight.w800,
    color: color,
  );

  static TextStyle headline([Color color = onSurface]) => TextStyle(
    fontFamily: 'Epilogue',
    fontSize: 20,
    height: 1.25,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w700,
    color: color,
  );

  static TextStyle title([Color color = onSurface]) => TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 15,
    height: 1.35,
    fontWeight: FontWeight.w700,
    color: color,
  );

  static TextStyle body([Color color = onSurfaceVariant]) => TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 13,
    height: 1.4,
    color: color,
  );

  static TextStyle bodySmall([Color color = onSurfaceVariant]) => TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 11.5,
    height: 1.35,
    letterSpacing: 0.1,
    color: color,
  );

  static TextStyle label([Color color = onSurfaceVariant]) => TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 11,
    height: 1.3,
    letterSpacing: 0.4,
    fontWeight: FontWeight.w600,
    color: color,
  );

  static TextStyle mono([Color color = primary]) => TextStyle(
    fontFamily: 'monospace',
    fontSize: 12,
    height: 1.3,
    letterSpacing: 0.2,
    fontWeight: FontWeight.w600,
    color: color,
  );

  static String heroFor(String restaurantId) {
    switch (restaurantId) {
      case 'd_verandah':
        return 'assets/dineout/dineout_the_verandah.jpg';
      case 'd_saffron_house':
      case 'd_copper_clay':
        return 'assets/dineout/dineout_saffron_smoke.jpg';
      case 'd_basil_bloom':
      case 'd_filter_room':
        return 'assets/dineout/dineout_basil_bloom.jpg';
      default:
        return 'assets/dineout/dineout_bamboo_courtyard.jpg';
    }
  }
}

class DiningStatusBadge extends StatelessWidget {
  const DiningStatusBadge({
    super.key,
    required this.label,
    this.background = DiningTokens.primary,
    this.foreground = Colors.white,
    this.dot = DiningTokens.accent,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label, style: DiningTokens.label(foreground)),
        ],
      ),
    );
  }
}

class DiningMetaTile extends StatelessWidget {
  const DiningMetaTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.width,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final double? width;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: EdgeInsets.all(compact ? 7 : 10),
      decoration: BoxDecoration(
        color: DiningTokens.surfaceLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: compact ? 15 : 18, color: DiningTokens.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: compact
                      ? DiningTokens.label().copyWith(fontSize: 10)
                      : DiningTokens.label(),
                  maxLines: 1,
                ),
                Text(
                  value,
                  style: compact
                      ? DiningTokens.title().copyWith(fontSize: 12)
                      : DiningTokens.title(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DiningInfoPill extends StatelessWidget {
  const DiningInfoPill({
    super.key,
    required this.icon,
    required this.label,
    this.iconColor = DiningTokens.primary,
  });

  final IconData icon;
  final String label;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: DiningTokens.surfaceLow,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: DiningTokens.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: iconColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: DiningTokens.label(DiningTokens.onSurface),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class DiningChoicePill extends StatelessWidget {
  const DiningChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? DiningTokens.primary : DiningTokens.surfaceLow,
          borderRadius: BorderRadius.circular(99),
          border: selected ? null : Border.all(color: DiningTokens.outline),
        ),
        child: Text(
          label,
          style: DiningTokens.label(
            selected ? Colors.white : DiningTokens.onSurface,
          ),
        ),
      ),
    );
  }
}

class DiningDashedDivider extends StatelessWidget {
  const DiningDashedDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1,
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: DiningTokens.outline, width: 1),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DiningPrimaryButton extends StatelessWidget {
  const DiningPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.trailing,
    this.foreground = Colors.white,
    this.background = DiningTokens.primary,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? trailing;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(DiningTokens.radius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DiningTokens.radius),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DiningTokens.title(
                      foreground,
                    ).copyWith(fontSize: 14),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailing, size: 18, color: foreground),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DiningSecondaryButton extends StatelessWidget {
  const DiningSecondaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.leading,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? leading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 44,
      child: Material(
        color: DiningTokens.surfaceLowest,
        borderRadius: BorderRadius.circular(DiningTokens.radius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DiningTokens.radius),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(DiningTokens.radius),
              border: Border.all(color: DiningTokens.outline),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (leading != null) ...[
                  Icon(leading, size: 17, color: DiningTokens.primary),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DiningTokens.label(
                      DiningTokens.primary,
                    ).copyWith(fontSize: 12),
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

class DiningDestructiveButton extends StatelessWidget {
  const DiningDestructiveButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.event_busy_outlined,
  });

  final String label;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(DiningTokens.radius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DiningTokens.radius),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(DiningTokens.radius),
              border: Border.all(color: DiningTokens.error),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: DiningTokens.error),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DiningTokens.title(
                      DiningTokens.error,
                    ).copyWith(fontSize: 13),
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

class DiningHeader extends StatelessWidget {
  const DiningHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onBack,
    this.badge,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Material(
          color: DiningTokens.surfaceLowest,
          shape: const CircleBorder(
            side: BorderSide(color: DiningTokens.outline),
          ),
          child: InkWell(
            onTap: onBack,
            child: const SizedBox(
              width: 38,
              height: 38,
              child: Icon(
                Icons.arrow_back,
                size: 19,
                color: DiningTokens.primary,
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
                title,
                style: DiningTokens.headline(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                subtitle,
                style: DiningTokens.bodySmall(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        if (badge != null) ...[
          const SizedBox(width: 8),
          DiningStatusBadge(label: badge!),
        ],
      ],
    );
  }
}

class DiningSealPainter extends CustomPainter {
  const DiningSealPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ring = (progress / 0.72).clamp(0.0, 1.0);
    final ringPaint = Paint()
      ..color = DiningTokens.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: size.width * 0.38),
      -math.pi / 2,
      2 * math.pi * ring,
      false,
      ringPaint,
    );
    final scale = 0.82 + 0.18 * (progress / 0.58).clamp(0.0, 1.0);
    canvas.drawCircle(
      center,
      size.width * 0.29 * scale,
      Paint()..color = DiningTokens.primary,
    );
    final check = ((progress - 0.28) / 0.45).clamp(0.0, 1.0);
    if (check > 0) {
      final s = size.width / 96;
      final path = Path()
        ..moveTo(36 * s, 48.5 * s)
        ..lineTo(44.5 * s, 56.5 * s)
        ..lineTo(61 * s, 40 * s);
      final metrics = path.computeMetrics().first;
      canvas.drawPath(
        metrics.extractPath(0, metrics.length * check),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * s
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(DiningSealPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
