import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:oxro/app/widgets/oxro_login_theme.dart';
import 'package:oxro/app/widgets/oxro_ui.dart';
import 'package:oxro/features/account/data/profile_store.dart';
import 'package:oxro/features/auth/presentation/screens/login_screen.dart';
import 'package:oxro/features/location/presentation/screens/location_screen.dart';

const _panels = [
  (
    title: 'Hot & fresh,\nstraight to your door',
    subtitle: 'Your favourite meals, freshly made and delivered to your door.',
  ),
  (
    title: 'Live tracking,\nlightning fast',
    subtitle:
        'Follow your rider in real time and see exactly when to expect your food.',
  ),
  (
    title: 'Daily offers,\nhappy tummy',
    subtitle: 'Find fresh deals every day on the food you love.',
  ),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final _pages = PageController();
  late final _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );
  int _active = 0;
  bool _initialised = false;
  bool _opening = false;
  bool _turning = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _float.stop();
      _float.value = 0;
    } else if (!_float.isAnimating) {
      _float.repeat();
    }
    if (!_initialised) {
      _initialised = true;
      for (final name in const [
        'burger',
        'pizza',
        'fries',
        'taco',
        'drink',
        'delivery_rider',
        'chicken',
        'dessert',
        'salad',
        'donut',
      ]) {
        final path = name.endsWith('.webp') ? name : '$name.png';
        precacheImage(AssetImage('assets/images/$path'), context);
      }
    }
  }

  Future<void> _showPage(int index) async {
    if (index == _active || _opening || _turning) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(index);
      return;
    }
    _turning = true;
    try {
      await _pages.animateToPage(
        index,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
      );
    } finally {
      _turning = false;
    }
  }

  Future<void> _showLocation() async {
    if (_opening) return;
    _opening = true;
    ProfileStore.instance.markOnboardingSeen();
    final reduce = MediaQuery.disableAnimationsOf(context);
    final transition = reduce
        ? Duration.zero
        : const Duration(milliseconds: 600);
    final route = PageRouteBuilder<void>(
      transitionDuration: transition,
      reverseTransitionDuration: transition,
      pageBuilder: (context, animation, secondaryAnimation) => LocationScreen(
        onComplete: (_) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
          );
        },
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(
            opacity: animation.drive(CurveTween(curve: Curves.easeInOut)),
            child: child,
          ),
    );
    try {
      await Navigator.of(context).pushReplacement(route);
    } finally {
      _opening = false;
    }
  }

  void _next() {
    if (_turning || _opening) return;
    if (_active == _panels.length - 1) {
      _showLocation();
    } else {
      _showPage(_active + 1);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: PhoneCanvas(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(
              child: OxroLoginSurface(child: SizedBox.expand()),
            ),
            SafeArea(
              minimum: const EdgeInsets.only(bottom: 16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxHeight < 700;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          23,
                          compact ? 13 : 22,
                          23,
                          compact ? 2 : 10,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(child: OxroLogo()),
                            const SizedBox(width: 12),
                            TextButton(
                              onPressed: _showLocation,
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFFFFB14E),
                                backgroundColor: Colors.transparent,
                                minimumSize: const Size(72, 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                ),
                                side: BorderSide.none,
                                elevation: 0,
                                shadowColor: Colors.transparent,
                                textStyle: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              child: const Text('Skip >'),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: PageView.builder(
                          controller: _pages,
                          itemCount: _panels.length,
                          onPageChanged: (value) =>
                              setState(() => _active = value),
                          itemBuilder: (context, index) => _OnboardingSlide(
                            index: index,
                            active: index == _active,
                            float: _float,
                            pages: _pages,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          19,
                          compact ? 12 : 23,
                          23,
                          compact ? 3 : 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: List.generate(
                                      _panels.length,
                                      (index) => Semantics(
                                        button: true,
                                        label:
                                            'Screen ${index + 1} of ${_panels.length}',
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => _showPage(index),
                                          child: SizedBox(
                                            width: index == _active
                                                ? 35.0
                                                : 19.0,
                                            height: 48,
                                            child: Center(
                                              child: AnimatedContainer(
                                                duration: reduced
                                                    ? Duration.zero
                                                    : const Duration(
                                                        milliseconds: 360,
                                                      ),
                                                curve: Curves.easeInOutCubic,
                                                width: index == _active
                                                    ? 27.0
                                                    : 7.0,
                                                height: 7,
                                                decoration: BoxDecoration(
                                                  color: index == _active
                                                      ? const Color(0xff60a5fa)
                                                      : const Color(0x77FFFFFF),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            _OnboardingOrangeButton(
                              label: _active == _panels.length - 1
                                  ? 'Get Started'
                                  : 'Next',
                              motion: _float,
                              onPressed: _next,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingSlide extends StatelessWidget {
  const _OnboardingSlide({
    required this.index,
    required this.active,
    required this.float,
    required this.pages,
  });

  final int index;
  final bool active;
  final Animation<double> float;
  final PageController pages;

  @override
  Widget build(BuildContext context) {
    final panel = _panels[index];
    final reduced = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 480;
        final type = (constraints.maxWidth * (compact ? .077 : .084))
            .clamp(24.0, 38.0)
            .toDouble();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: AnimatedBuilder(
                animation: Listenable.merge([float, pages]),
                builder: (context, _) {
                  final distance = pages.hasClients
                      ? (pages.page ?? index.toDouble()) - index
                      : 0.0;
                  return Transform.translate(
                    offset: Offset(
                      reduced ? 0.0 : distance.clamp(-1.0, 1.0) * 37.0,
                      0.0,
                    ),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: 390,
                        height: 371,
                        child: _FoodScene(
                          index: index,
                          float: float,
                          phase: float.value,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(24, compact ? 5 : 12, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SlideTextReveal(
                    active: active,
                    reduced: reduced,
                    start: 0.0,
                    end: .72,
                    child: Text(
                      panel.title,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: type,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -type * .06,
                        height: 1.09,
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 7 : 12),
                  _SlideTextReveal(
                    active: active,
                    reduced: reduced,
                    start: .24,
                    end: 1.0,
                    child: Text(
                      panel.subtitle,
                      style: TextStyle(
                        color: const Color(0xFFDCEBFF),
                        fontSize: compact ? 13.0 : 14.0,
                        height: 1.55,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FoodScene extends StatelessWidget {
  const _FoodScene({
    required this.index,
    required this.phase,
    required this.float,
  });

  final int index;
  final double phase;
  final Animation<double> float;

  Widget food(
    String name,
    double x,
    double y,
    double width,
    double height,
    double delay,
    double angle,
  ) {
    final turn = phase * math.pi * 4 + delay;
    return Positioned(
      left: x,
      top: y + math.sin(turn) * 7,
      width: width,
      height: height,
      child: Transform.rotate(
        angle: angle + math.cos(turn) * .048,
        child: Image.asset(
          'assets/images/$name.png',
          excludeFromSemantics: true,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const labelFor = [
      'Burger, pizza, fries, taco and a cold drink',
      'OXRO delivery rider with branded food bag and orange scooter',
      'Fried chicken with salad, desserts and a fifty percent off offer',
    ];
    return Semantics(
      label: labelFor[index],
      image: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _StageLines(index, float)),
          ),
          Positioned(
            left: 78,
            top: 62,
            width: 234,
            height: 234,
            child: GlassPanel(
              radius: 150,
              blur: 14,
              tint: const Color(0x11E6F5FF),
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: Alignment(-.32, -.40),
                    radius: .74,
                    colors: [Color(0x69C8F8FF), Color(0x06173ADA)],
                  ),
                ),
              ),
            ),
          ),
          if (index == 0) ...[
            food('pizza', 28, 39, 94, 107, .45, -.18),
            food('drink', 301, 43, 65, 114, 2.55, .17),
            food('burger', 84, 74, 221, 227, 0, -.055),
            food('taco', 23, 239, 104, 82, 1.1, -.10),
            food('fries', 296, 216, 79, 112, 3.3, .17),
          ],
          if (index == 1) ...[
            food('delivery_rider', 27, 42, 336, 290, .25, 0),
            Positioned(
              right: 18,
              top: 49 + math.sin(phase * math.pi * 4 + .6) * 5,
              child: const _DeliveryChip(
                icon: Icons.location_on_rounded,
                text: '2.1 km away',
              ),
            ),
            Positioned(
              left: 24,
              bottom: 44 + math.sin(phase * math.pi * 4 + 1.8) * 6,
              child: const _DeliveryChip(
                icon: Icons.timer_rounded,
                text: '12 min',
              ),
            ),
          ],
          if (index == 2) ...[
            food('dessert', 26, 67, 96, 91, .5, -.13),
            food('chicken', 82, 76, 225, 218, .37, .02),
            food('donut', 35, 238, 87, 83, 1.8, -.20),
            food('salad', 273, 229, 96, 96, 2.7, .14),
            Positioned(
              right: 28,
              top: 42 + math.sin(phase * math.pi * 4 + 1) * 6,
              child: Transform.rotate(
                angle: .12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(
                      colors: [oxroAmber, oxroOrange],
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x55FF6A13),
                        blurRadius: 17,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                    child: Text(
                      '50% OFF',
                      style: TextStyle(
                        color: Color(0xFF402008),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DeliveryChip extends StatelessWidget {
  const _DeliveryChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => GlassPanel(
    radius: 16,
    tint: const Color(0x58203686),
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: const Color(0xFFFFBC67), size: 18),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ],
    ),
  );
}

class _StageLines extends CustomPainter {
  _StageLines(this.index, this.float) : super(repaint: float);

  final int index;
  final Animation<double> float;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, 179);
    final thin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x44D8F4FF);
    for (final radius in [126.0, 140.0]) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -.78,
        4.95,
        false,
        thin,
      );
    }
    if (index != 1) {
      final sparkle = Paint()..color = const Color(0xC6FFE0AD);
      for (final point in const [
        Offset(124, 52),
        Offset(331, 166),
        Offset(67, 202),
        Offset(245, 313),
      ]) {
        canvas.drawCircle(point, 2.3, sparkle);
      }
      return;
    }
    final route = Path()
      ..moveTo(29, 237)
      ..cubicTo(53, 298, 138, 318, 209, 282)
      ..cubicTo(281, 248, 306, 176, 255, 135)
      ..cubicTo(224, 109, 238, 74, 326, 98);
    final metric = route.computeMetrics().first;
    final routePaint = Paint()
      ..color = const Color(0xA3CDEEFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round;
    final dashOffset = (float.value * 240) % 12;
    for (double start = -dashOffset; start < metric.length; start += 12) {
      final end = math.min(start + 5.5, metric.length);
      if (end > 0) {
        final s = math.max(0.0, start).toDouble();
        canvas.drawPath(metric.extractPath(s, end), routePaint);
      }
    }
    final point = metric
        .getTangentForOffset(metric.length * ((float.value * 2 + .14) % 1))
        ?.position;
    if (point != null) {
      canvas.drawCircle(point, 9, Paint()..color = const Color(0x43FFB13D));
      canvas.drawCircle(point, 4.4, Paint()..color = oxroAmber);
    }
  }

  @override
  bool shouldRepaint(_StageLines oldDelegate) =>
      oldDelegate.index != index || oldDelegate.float != float;
}

/// Replay on each activation (including back swipes), without changing layout.
class _SlideTextReveal extends StatelessWidget {
  const _SlideTextReveal({
    required this.active,
    required this.reduced,
    required this.start,
    required this.end,
    required this.child,
  });

  final bool active;
  final bool reduced;
  final double start;
  final double end;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduced) return child;
    if (!active) {
      return Opacity(
        opacity: .18,
        child: Transform.translate(offset: const Offset(0, 16), child: child),
      );
    }
    return TweenAnimationBuilder<double>(
      key: const ValueKey('onboarding-text-reveal'),
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 760),
      builder: (context, value, child) {
        final t = Interval(
          start,
          end,
          curve: Curves.easeOutCubic,
        ).transform(value);
        return Opacity(
          opacity: .18 + .82 * t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 16),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _OnboardingOrangeButton extends StatefulWidget {
  const _OnboardingOrangeButton({
    required this.label,
    required this.motion,
    required this.onPressed,
  });

  final String label;
  final Animation<double> motion;
  final VoidCallback? onPressed;

  @override
  State<_OnboardingOrangeButton> createState() =>
      _OnboardingOrangeButtonState();
}

class _OnboardingOrangeButtonState extends State<_OnboardingOrangeButton>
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
          borderRadius: BorderRadius.circular(14),
          boxShadow: enabled
              ? const [
                  BoxShadow(
                    color: Color(0x38FF781C),
                    blurRadius: 14,
                    offset: Offset(0, 5),
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: enabled
                    ? const Color(0xFFFFC17B)
                    : const Color(0xFF66739A),
                width: 1.2,
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: enabled
                    ? const [
                        Color(0xFFFFB14E),
                        Color(0xFFFF8B28),
                        Color(0xFFF47719),
                      ]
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
                        child: CustomPaint(
                          painter: _OnboardingShimmer(widget.motion),
                        ),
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
                                  ? const Color(0xFF341703)
                                  : const Color(0xFFDEEBFF),
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: enabled
                              ? const Color(0xFF341703)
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

class _OnboardingShimmer extends CustomPainter {
  _OnboardingShimmer(this.animation) : super(repaint: animation);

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
        colors: [Color(0x00FFFFFF), Color(0x2EFFFFFF), Color(0x00FFFFFF)],
      ).createShader(bounds);
    canvas.drawRect(bounds, paint);
  }

  @override
  bool shouldRepaint(_OnboardingShimmer oldDelegate) =>
      oldDelegate.animation != animation;
}
