import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

const oxroOrange = Color(0xFFFF6A13);
const oxroAmber = Color(0xFFFFB13D);
const oxroBlue = Color(0xFF0033FF);
const oxroSky = Color(0xFF2BC4FF);

/// Keeps the portrait layout at a readable width on web and tablets.
class PhoneCanvas extends StatelessWidget {
  const PhoneCanvas({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFF070C28),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 450),
        child: ClipRect(child: child),
      ),
    ),
  );
}

class OxroLogo extends StatelessWidget {
  const OxroLogo({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'OXRO',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: Image.asset(
            'assets/logo.png',
            width: 43,
            height: 43,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          'OXRO',
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
          ),
        ),
      ],
    ),
  );
}

class Atmosphere extends StatelessWidget {
  const Atmosphere({
    required this.colors,
    required this.glow,
    required this.particles,
    super.key,
  });

  final List<Color> colors;
  final Color glow;
  final Animation<double> particles;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
              stops: const [0, .56, 1],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(.2, -.42),
              radius: .63,
              colors: [glow.withValues(alpha: .63), glow.withValues(alpha: 0)],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -.18),
              radius: .87,
              stops: [0, .61, 1],
              colors: [Color(0x00090E2F), Color(0x08090E2F), Color(0x68070E30)],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/images/grain.png'),
              repeat: ImageRepeat.repeat,
              fit: BoxFit.none,
              alignment: Alignment.topLeft,
            ),
          ),
        ),
        RepaintBoundary(child: CustomPaint(painter: _Particles(particles))),
      ],
    ),
  );
}

class _Particles extends CustomPainter {
  _Particles(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (var i = 0; i < 25; i++) {
      final rate = 1 + i % 2;
      final progress = ((i * .381966 + animation.value * rate) % 1.0);
      final y = size.height * (.13 + (1 - progress) * .48);
      final x = size.width * (.07 + ((i * .618034) % 1) * .86);
      final life = math.sin(progress * math.pi);
      paint.color = (i % 4 == 0 ? const Color(0xFFFFCF8F) : Colors.white)
          .withValues(alpha: life * (.14 + i % 5 * .055));
      canvas.drawCircle(Offset(x, y), .7 + i % 4 * .36, paint);
    }
  }

  @override
  bool shouldRepaint(_Particles oldDelegate) =>
      oldDelegate.animation != animation;
}

class GlassPanel extends StatelessWidget {
  const GlassPanel({
    required this.child,
    this.radius = 24,
    this.padding = EdgeInsets.zero,
    this.tint = const Color(0x20FFFFFF),
    this.blur = 16,
    super.key,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color tint;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: corners,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: corners,
            color: tint,
            border: Border.all(color: const Color(0x46FFFFFF)),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class OrangeButton extends StatefulWidget {
  const OrangeButton({
    required this.label,
    required this.motion,
    required this.onPressed,
    this.icon = Icons.arrow_forward_rounded,
    super.key,
  });

  final String label;
  final Animation<double> motion;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  State<OrangeButton> createState() => _OrangeButtonState();
}

class _OrangeButtonState extends State<OrangeButton>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: _pressed && enabled && !reduce ? .95 : 1,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 130),
      child: Container(
        constraints: const BoxConstraints(minHeight: 57),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: enabled
              ? const [
                  BoxShadow(
                    color: Color(0x44FF771A),
                    blurRadius: 20,
                    offset: Offset(0, 7),
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: enabled
                    ? const Color(0xFFFFC17B)
                    : const Color(0xFF66739A),
                width: 1.2,
              ),
              gradient: LinearGradient(
                colors: enabled
                    ? const [oxroAmber, oxroOrange]
                    : const [Color(0xFF495889), Color(0xFF364270)],
              ),
            ),
            child: InkWell(
              onTap: widget.onPressed,
              onHighlightChanged: (value) {
                if (_pressed != value) setState(() => _pressed = value);
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (enabled && !reduce)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(painter: _Shimmer(widget.motion)),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 17, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            widget.label,
                            style: TextStyle(
                              color: enabled
                                  ? const Color(0xFF372007)
                                  : const Color(0xFFDEEBFF),
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Icon(
                          widget.icon,
                          color: enabled
                              ? const Color(0xFF372007)
                              : const Color(0xFFC2D3F5),
                          size: 20,
                        ),
                      ],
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

class _Shimmer extends CustomPainter {
  _Shimmer(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final phase = ((animation.value * 2 + .15) % 1) / .39;
    if (phase > 1) return;
    final x = -size.height + phase * (size.width + size.height * 2);
    final bounds = Rect.fromLTWH(x - 33, 0, 65, size.height);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [Color(0x00FFFFFF), Color(0x74FFFFFF), Color(0x00FFFFFF)],
      ).createShader(bounds);
    canvas.drawRect(bounds, paint);
  }

  @override
  bool shouldRepaint(_Shimmer oldDelegate) =>
      oldDelegate.animation != animation;
}
