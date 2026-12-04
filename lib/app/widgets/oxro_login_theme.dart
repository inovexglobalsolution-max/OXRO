import 'package:flutter/material.dart';

/// The exact gradient and glow geometry used by the existing LoginScreen hero.
/// No grain texture, vignette or floating background particles.
class OxroLoginSurface extends StatelessWidget {
  const OxroLoginSurface({super.key, required this.child});

  final Widget child;

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xff050d26), Color(0xff0b1e4f), Color(0xff1d4ed8)],
    stops: [0, .48, 1],
  );

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: gradient),
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        const Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _LoginGlowPainter()),
          ),
        ),
        child,
      ],
    ),
  );
}

class _LoginGlowPainter extends CustomPainter {
  const _LoginGlowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset center, double radius, Color color) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withAlpha(0)],
          ).createShader(rect),
      );
    }

    glow(Offset(size.width, 0), size.width * .82, const Color(0x5538bdf8));
    glow(
      Offset(0, size.height * .34),
      size.width * .65,
      const Color(0xc009183e),
    );
    glow(
      Offset(size.width * .9, size.height),
      size.width * .75,
      const Color(0x4560a5fa),
    );
  }

  @override
  bool shouldRepaint(covariant _LoginGlowPainter oldDelegate) => false;
}
