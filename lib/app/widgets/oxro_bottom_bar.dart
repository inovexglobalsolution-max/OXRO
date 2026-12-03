import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

const _navy = Color(0xFF0A2472);
const _orange = Color(0xFFFF5A1F);
const _ink = Color(0xFF27272A);
const _labels = ['Food', 'Dining', 'Orders', 'Offers', 'OXRO AI'];
const _navKeys = [
  'nav_food',
  'nav_dining',
  'nav_orders',
  'nav_offers',
  'nav_ai',
];
const _defaultAiIcon = 'assets/icons/oxro_ai.png';
const _iconAssets = 'assets/icons/';
const _accents = [
  Color(0xFF002E69),
  Color(0xFF60A5FA),
  Color(0xFF34D399),
  Color(0xFFC084FC),
  Color(0xFF38BDF8),
];
const _pills = [
  Color(0x380131F3),
  Color(0x3360A5FA),
  Color(0x3334D399),
  Color(0x33C084FC),
  Color(0x3338BDF8),
];
const _washes = [
  Color(0x240131F3),
  Color(0x2460A5FA),
  Color(0x2434D399),
  Color(0x24C084FC),
  Color(0x2438BDF8),
];

Widget _svg(String name, [double size = 22]) => SvgPicture.asset(
  '$_iconAssets$name.svg',
  width: size,
  height: size,
  fit: BoxFit.contain,
);

// Piecewise keyframes in normalized time. Each pair is [time, value].
double _key(double t, List<List<double>> keys) {
  for (var i = 1; i < keys.length; i++) {
    if (t <= keys[i][0]) {
      final a = keys[i - 1], b = keys[i];
      return a[1] +
          (b[1] - a[1]) * ((t - a[0]) / (b[0] - a[0])).clamp(0.0, 1.0);
    }
  }
  return keys.last[1];
}

/// Use in Scaffold.bottomNavigationBar. The host controls tab and cart state.
class OxroBottomBar extends StatelessWidget {
  const OxroBottomBar({
    super.key,
    required this.selectedIndex,
    required this.onTabChanged,
    this.cartCount = 0,
    this.cartTotal = 0,
    this.showCartPreview = true,
    this.showOfferDot = true,
    this.onCartTap,
    this.onCartDismiss,
    this.aiIcon,
  }) : assert(selectedIndex >= 0 && selectedIndex < 5);

  final int selectedIndex;
  final ValueChanged<int> onTabChanged;
  final int cartCount;
  final num cartTotal;
  final bool showCartPreview;
  final bool showOfferDot;
  final VoidCallback? onCartTap;
  final VoidCallback? onCartDismiss;
  final ImageProvider? aiIcon;

  @override
  Widget build(BuildContext context) {
    final visible = showCartPreview && cartCount > 0;
    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (visible) ...[
                  _CartPill(
                    key: const ValueKey('nav_cart'),
                    count: cartCount,
                    total: cartTotal,
                    onTap: onCartTap ?? () => onTabChanged(2),
                    onDismiss: onCartDismiss,
                  ),
                  const SizedBox(height: 7),
                ],
                DecoratedBox(
                  key: const ValueKey('nav_bar'),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: _navy.withValues(alpha: .08)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1A0A2472),
                        blurRadius: 32,
                        offset: Offset(0, 12),
                      ),
                      BoxShadow(
                        color: Color(0x0D0F172A),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      children: [
                        const Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF071952),
                                  _navy,
                                  Color(0xFF0F2E8A),
                                ],
                                stops: [0, .52, 1],
                                transform: _CssGradientTransform(),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(9, 1, 9, 9),
                          child: Row(
                            children: [
                              for (var i = 0; i < 5; i++) ...[
                                if (i > 0) const SizedBox(width: 2),
                                Expanded(
                                  child: i == 0
                                      ? KeyedSubtree(
                                          key: const ValueKey('nav_home'),
                                          child: _DockTab(
                                            key: ValueKey(_navKeys[i]),
                                            index: i,
                                            selected: i == selectedIndex,
                                            showOfferDot: showOfferDot,
                                            aiIcon: aiIcon,
                                            onTap: () => onTabChanged(i),
                                          ),
                                        )
                                      : _DockTab(
                                          key: ValueKey(_navKeys[i]),
                                          index: i,
                                          selected: i == selectedIndex,
                                          showOfferDot: showOfferDot,
                                          aiIcon: aiIcon,
                                          onTap: () => onTabChanged(i),
                                        ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(painter: _RimPainter()),
                          ),
                        ),
                      ],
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

// Gradient is computed using CSS's projected-corner geometry instead of a
// box-relative diagonal, so the angle remains constant on different widths.
class _CssGradientTransform extends GradientTransform {
  const _CssGradientTransform();

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    const dx = .70710678, dy = .70710678;
    final w = bounds.width, h = bounds.height;
    if (w <= 0 || h <= 0) return Matrix4.identity();
    final span = dx * w + dy * h;
    final oldLength = Offset(w, h).distance;
    final c = (w * dx + h * dy) / oldLength;
    final s = (w * dy - h * dx) / oldLength;
    final k = span / oldLength;
    final a = c * k, b = s * k;
    final x = bounds.center.dx, y = bounds.center.dy;
    return Matrix4.identity()
      ..setEntry(0, 0, a)
      ..setEntry(0, 1, -b)
      ..setEntry(1, 0, b)
      ..setEntry(1, 1, a)
      ..setEntry(0, 3, x - a * x + b * y)
      ..setEntry(1, 3, y - b * x - a * y);
  }
}

class _RimPainter extends CustomPainter {
  const _RimPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rim = RRect.fromRectAndRadius(
      rect.deflate(.5),
      const Radius.circular(23.5),
    );
    canvas.drawRRect(
      rim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x24FFFFFF),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(1), const Radius.circular(23)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x2EFFFFFF), Color(0x00FFFFFF)],
          stops: [0, .18],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _RimPainter oldDelegate) => false;
}

class _DockTab extends StatefulWidget {
  const _DockTab({
    super.key,
    required this.index,
    required this.selected,
    required this.showOfferDot,
    required this.onTap,
    this.aiIcon,
  });

  final int index;
  final bool selected;
  final bool showOfferDot;
  final VoidCallback onTap;
  final ImageProvider? aiIcon;

  @override
  State<_DockTab> createState() => _DockTabState();
}

class _DockTabState extends State<_DockTab> with TickerProviderStateMixin {
  bool _pressed = false;
  bool _reduce = false;
  late final AnimationController _loop, _burst, _dot, _check;
  static const _periods = [1500, 1400, 1800, 1500, 1800];

  @override
  void initState() {
    super.initState();
    _loop = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _periods[widget.index]),
    );
    _burst = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.index == 3 ? 600 : 550),
      value: 1,
    );
    _dot = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _check = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: widget.selected ? 0 : 1,
    );
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (_reduce != reduce) {
      _reduce = reduce;
      _sync();
    }
  }

  void _sync() {
    if (widget.selected && !_reduce) {
      if (!_loop.isAnimating) _loop.repeat();
      if (widget.index == 2 && _check.value < 1) _check.forward();
    } else {
      _loop.stop();
      _loop.value = 0;
      _burst.value = 1;
      _check.value = 1;
    }
    if (widget.index == 3 && widget.showOfferDot && !_reduce) {
      if (!_dot.isAnimating) _dot.repeat();
    } else {
      _dot.stop();
      _dot.value = 0;
    }
  }

  @override
  void didUpdateWidget(covariant _DockTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected && !_reduce) {
      _loop.value = 0;
      _burst.forward(from: 0);
      if (widget.index == 2) _check.forward(from: 0);
    }
    _sync();
  }

  @override
  void dispose() {
    _loop.dispose();
    _burst.dispose();
    _dot.dispose();
    _check.dispose();
    super.dispose();
  }

  void _tap() {
    if (widget.selected && !_reduce) {
      _burst.forward(from: 0);
      if (widget.index == 2) _check.forward(from: 0);
    }
    widget.onTap();
  }

  Widget _layer(String name) => _svg(name);

  Widget _icon() {
    final on = widget.selected, active = on && !_reduce;
    final state = on ? 'on' : 'off';
    final loop = active ? Curves.easeInOut.transform(_loop.value) : 0.0;
    final bursting = active && _burst.isAnimating;
    final burst = bursting ? _burst.value : 0.0;
    final phase = bursting ? burst : loop;
    const size = 22.0;
    switch (widget.index) {
      case 0:
        final sx = bursting
            ? _key(burst, [
                [0, 1],
                [.35, 1.12],
                [.65, .96],
                [1, 1],
              ])
            : 1.0;
        final sy = bursting
            ? _key(burst, [
                [0, 1],
                [.35, .92],
                [.65, 1.06],
                [1, 1],
              ])
            : 1.0;
        final y = bursting
            ? _key(burst, [
                [0, 0],
                [.35, 1.5],
                [.65, -2],
                [1, 0],
              ])
            : 0.0;
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              Transform.translate(
                offset: Offset(0, y),
                child: Transform(
                  transform: Matrix4.diagonal3Values(sx, sy, 1),
                  alignment: const Alignment(0, .25),
                  child: _layer('food_${state}_bowl'),
                ),
              ),
              for (var i = 1; i <= 3; i++) _steam(i, state, active),
            ],
          ),
        );
      case 1:
        final angle = active
            ? _key(phase, [
                    [0, 0],
                    [.3, 12],
                    [.6, -5],
                    [1, 0],
                  ]) *
                  .01745329252
            : 0.0;
        final x = active
            ? _key(phase, [
                [0, 0],
                [.3, 1.2],
                [.6, 0],
                [1, 0],
              ])
            : 0.0;
        final y = active
            ? _key(phase, [
                [0, 0],
                [.3, -1],
                [.6, 0],
                [1, 0],
              ])
            : 0.0;
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              Transform.translate(
                offset: Offset(x, y),
                child: Transform.rotate(
                  angle: angle,
                  alignment: const Alignment(-.25, .5),
                  child: _layer('dining_${state}_fork'),
                ),
              ),
              Transform.translate(
                offset: Offset(-x, y),
                child: Transform.rotate(
                  angle: -angle,
                  alignment: const Alignment(.4167, .5),
                  child: _layer('dining_${state}_knife'),
                ),
              ),
            ],
          ),
        );
      case 2:
        final y = active
            ? _key(phase, [
                [0, 0],
                [.35, -3],
                [.7, 1],
                [1, 0],
              ])
            : 0.0;
        final scale = active
            ? _key(phase, [
                [0, 1],
                [.35, 1.06],
                [.7, .97],
                [1, 1],
              ])
            : 1.0;
        return Transform.translate(
          offset: Offset(0, y),
          child: Transform.scale(
            scale: scale,
            alignment: const Alignment(0, .1667),
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _layer('orders_${state}_bag'),
                  CustomPaint(
                    painter: _CheckPainter(
                      on,
                      active ? Curves.easeOut.transform(_check.value) : 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      case 3:
        final angle = active
            ? _key(phase, [
                    [0, 0],
                    [.25, -10],
                    [.55, 8],
                    [.8, -4],
                    [1, 0],
                  ]) *
                  .01745329252
            : 0.0;
        return Transform.rotate(
          angle: angle,
          alignment: const Alignment(-.4167, -.4167),
          child: _layer('offers_${state}_tag'),
        );
      default:
        final scale = !on
            ? 1.0
            : !active
            ? 1.08
            : bursting
            ? _key(burst, [
                [0, .88],
                [.5, 1.18],
                [1, 1.06],
              ])
            : _key(loop, [
                [0, 1.06],
                [.5, 1.12],
                [1, 1.06],
              ]);
        final angle = bursting
            ? _key(burst, [
                    [0, -8],
                    [.5, 6],
                    [1, 0],
                  ]) *
                  .01745329252
            : 0.0;
        final y = active && !bursting
            ? _key(loop, [
                [0, 0],
                [.5, -2.5],
                [1, 0],
              ])
            : 0.0;
        return Transform.translate(
          offset: Offset(0, y),
          child: Transform.rotate(
            angle: angle,
            child: Transform.scale(
              scale: scale,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: on
                      ? const [
                          BoxShadow(
                            color: Color(0x8C38BDF8),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ]
                      : const [],
                ),
                child: Image(
                  image: widget.aiIcon ?? const AssetImage(_defaultAiIcon),
                  width: 26,
                  height: 26,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.smart_toy_outlined,
                    size: 26,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        );
    }
  }

  Widget _steam(int i, String state, bool active) {
    if (!active) return _layer('food_${state}_steam$i');
    final raw = (_loop.value - (i - 1) * .35 / 1.5) % 1.0;
    final t = Curves.easeInOut.transform(raw);
    final y = _key(t, [
      [0, 2],
      [.45, -2.5],
      [1, -6],
    ]);
    final sy = _key(t, [
      [0, .85],
      [.45, 1.1],
      [1, .95],
    ]);
    final opacity = _key(t, [
      [0, .2],
      [.45, 1],
      [1, 0],
    ]);
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, y),
        child: Transform(
          transform: Matrix4.diagonal3Values(1, sy, 1),
          alignment: const Alignment(0, -.4),
          child: _layer('food_${state}_steam$i'),
        ),
      ),
    );
  }

  Widget _offerDot() {
    final t = _reduce ? 0.0 : Curves.easeInOut.transform(_dot.value);
    final k = _key(t, [
      [0, 0],
      [.5, 1],
      [1, 0],
    ]);
    return Transform.scale(
      scale: 1 + .22 * k,
      child: Container(
        key: const ValueKey('nav_offers_badge'),
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: const Color(0xFF34D399),
          shape: BoxShape.circle,
          border: Border.all(color: _navy, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF34D399).withValues(alpha: .6 * (1 - k)),
              spreadRadius: 4 * k,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected, i = widget.index, accent = _accents[i];
    final borderAlpha = [.42, .4, .4, .4, .42][i];
    final shadowAlpha = [.5, .45, .45, .45, .48][i];
    return Semantics(
      button: true,
      selected: selected,
      label: _labels[i],
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                selected ? _washes[i] : Colors.transparent,
                Colors.transparent,
              ],
              stops: const [0, .78],
            ),
          ),
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: AnimatedScale(
                  scale: selected ? 1 : 0,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: 26,
                    height: 3,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(4),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: shadowAlpha),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 10, 2, 3),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      scale: _pressed ? .90 : 1,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        width: 44,
                        height: 30,
                        transform: Matrix4.translationValues(
                          0,
                          selected ? -1 : 0,
                          0,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? _pills[i] : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? accent.withValues(alpha: borderAlpha)
                                : Colors.transparent,
                          ),
                          boxShadow: selected
                              ? const [
                                  BoxShadow(
                                    color: Color(0x2E000000),
                                    blurRadius: 12,
                                    offset: Offset(0, 4),
                                  ),
                                ]
                              : const [],
                        ),
                        child: AnimatedBuilder(
                          animation: Listenable.merge([
                            _loop,
                            _burst,
                            _dot,
                            _check,
                          ]),
                          builder: (context, _) => Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              AnimatedScale(
                                scale: selected && i != 4 ? 1.06 : 1,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutBack,
                                child: _icon(),
                              ),
                              if (i == 3 && widget.showOfferDot)
                                Positioned(
                                  top: 2,
                                  right: 7,
                                  child: _offerDot(),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 150),
                      style:
                          (Theme.of(context).textTheme.bodySmall ??
                                  const TextStyle())
                              .copyWith(
                                fontSize: 11,
                                height: 14 / 11,
                                letterSpacing: -.11,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected
                                    ? Colors.white
                                    : const Color(0xFFCBD5E1),
                              ),
                      child: Text(
                        _labels[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Draw the exact three source SVG vertices, revealing the stroke by path length.
class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.selected, this.progress);

  final bool selected;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final path = selected
        ? (Path()
            ..moveTo(9.2, 14.5)
            ..lineTo(11.1, 16.4)
            ..lineTo(15, 12.5))
        : (Path()
            ..moveTo(9.5, 14.2)
            ..lineTo(11.3, 16)
            ..lineTo(14.7, 12.4));
    final metric = path.computeMetrics().first;
    final fraction = (progress * 2).clamp(0.0, 1.0);
    if (fraction > 0) {
      canvas.drawPath(
        metric.extractPath(0, metric.length * fraction),
        Paint()
          ..color =
              (selected ? const Color(0xFF071952) : const Color(0xFF34D399))
                  .withValues(alpha: .4 + .6 * fraction)
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 2.2 : 2.1
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CheckPainter old) =>
      selected != old.selected || progress != old.progress;
}

class _CartPill extends StatefulWidget {
  const _CartPill({
    super.key,
    required this.count,
    required this.total,
    required this.onTap,
    this.onDismiss,
  });

  final int count;
  final num total;
  final VoidCallback onTap;
  final VoidCallback? onDismiss;

  @override
  State<_CartPill> createState() => _CartPillState();
}

class _CartPillState extends State<_CartPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodySmall ?? const TextStyle();
    final total = widget.total,
        count = widget.count,
        onDismiss = widget.onDismiss;
    final amount = total % 1 == 0
        ? total.toStringAsFixed(0)
        : total.toStringAsFixed(2);
    return AnimatedScale(
      scale: _pressed ? .96 : 1,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutBack,
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Positioned(
              bottom: -1.65,
              child: Transform.rotate(
                angle: .7853981634,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: _ink,
                    border: Border(
                      bottom: BorderSide(color: Color(0x14FFFFFF)),
                      right: BorderSide(color: Color(0x14FFFFFF)),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(7, 6, 9, 6),
              decoration: BoxDecoration(
                color: _ink,
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x38181411),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Color(0x1F181411),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0x1FFFFFFF)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        key: const ValueKey('nav_cart_button'),
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: _orange,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x6BFF5A1F),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: _svg('cart', 15),
                      ),
                      Positioned(
                        top: -3,
                        right: -3,
                        child: Container(
                          key: ValueKey('bag_badge_${widget.count}'),
                          constraints: const BoxConstraints(minWidth: 14),
                          height: 14,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: _ink),
                          ),
                          child: Text(
                            '$count',
                            key: const ValueKey('bag_badge_count'),
                            style: base.copyWith(
                              fontSize: 9.5,
                              height: 1,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFC2410C),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'Cart • ₹$amount',
                    style: base.copyWith(
                      fontSize: 11.5,
                      height: 14 / 11.5,
                      letterSpacing: -.115,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 7),
                  _svg('chevron', 12),
                  if (onDismiss != null) ...[
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: 'Dismiss cart preview',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onDismiss,
                        child: Container(
                          width: 18,
                          height: 18,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: Color(0x1FFFFFFF),
                            shape: BoxShape.circle,
                          ),
                          child: _svg('dismiss', 10),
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
  }
}
