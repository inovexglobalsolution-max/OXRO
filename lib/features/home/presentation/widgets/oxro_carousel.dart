import 'package:flutter/material.dart';

class OxroPromo {
  const OxroPromo({
    required this.id,
    required this.asset,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.color,
    required this.badgeColor,
    required this.badgeText,
    required this.subtitleColor,
    this.badgeIcon,
    Color? actionColor,
  }) : actionColor = actionColor ?? color;
  final String id, asset, badge, title, subtitle, action;
  final Color color, badgeColor, badgeText, subtitleColor, actionColor;
  final IconData? badgeIcon;
}

const oxroPromos = <OxroPromo>[
  OxroPromo(
    id: 'gourmet',
    asset: 'banner_gourmet_feast.jpg',
    badge: 'OXRO GOURMET',
    title: 'Flat 50% Off',
    subtitle: 'Chef kitchens • Code OXRO50',
    action: 'Order Now',
    color: Color(0xFF0051AF),
    badgeColor: Color(0xFFD97706),
    badgeText: Color(0xFF261814),
    subtitleColor: Color(0xFFECF0FF),
  ),
  OxroPromo(
    id: 'biryani',
    asset: 'banner_midnight_biryani.jpg',
    badge: 'LATE NIGHT • 2 AM',
    title: 'Royal Biryani',
    subtitle: 'Up to ₹150 off dum handis',
    action: 'Explore',
    color: Color(0xFFC2410C),
    badgeColor: Color(0xFFFE932C),
    badgeText: Color(0xFF663500),
    subtitleColor: Color(0xFFFFECE7),
    actionColor: Color(0xFF9B2F00),
  ),
  OxroPromo(
    id: 'breakfast',
    asset: 'banner_hot_breakfast.jpg',
    badge: 'MORNING SPECIAL',
    title: 'Hot Breakfast',
    subtitle: 'Dosa, idli & coffee nearby',
    action: 'Get Fast',
    color: Color(0xFF904D00),
    badgeColor: Colors.white,
    badgeText: Color(0xFF904D00),
    subtitleColor: Colors.white,
    badgeIcon: Icons.wb_sunny_outlined,
  ),
  OxroPromo(
    id: 'party',
    asset: 'banner_group_feast.jpg',
    badge: 'GROUP COMBO',
    title: 'Party Box @ ₹399',
    subtitle: 'Burgers, fries & dips for 4',
    action: 'Grab Deal',
    color: Color(0xFF261814),
    badgeColor: Color(0xFFD97706),
    badgeText: Color(0xFF261814),
    subtitleColor: Color(0xFFE1BFB5),
    actionColor: Color(0xFF261814),
  ),
  OxroPromo(
    id: 'healthy',
    asset: 'banner_healthy_bowls.jpg',
    badge: 'CLEAN EATS',
    title: 'Protein Bowls',
    subtitle: 'Fresh meals under 450 kcal',
    action: 'Try Fresh',
    color: Color(0xFF15803D),
    badgeColor: Colors.white,
    badgeText: Color(0xFF15803D),
    subtitleColor: Colors.white,
  ),
];

/// Native Flutter, self-contained carousel. CTA routing belongs to the parent.
class OxroCarousel extends StatefulWidget {
  const OxroCarousel({
    super.key,
    this.onPromoTap,
    this.height = 185,
    this.autoPlay = true,
    this.assetDirectory = 'assets/banners',
  });
  final ValueChanged<OxroPromo>? onPromoTap;
  final double height;
  final bool autoPlay;
  final String assetDirectory;
  @override
  State<OxroCarousel> createState() => _OxroCarouselState();
}

class _OxroCarouselState extends State<OxroCarousel>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const _initial = 10000; // divisible by 5: starts at Gourmet
  late final PageController _pages = PageController(initialPage: _initial);
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4500),
  );
  int _page = _initial;
  bool _reduced = false,
      _enabled = true,
      _foreground = true,
      _dragging = false,
      _moving = false,
      _hover = false;
  int get _active => _page % oxroPromos.length;
  bool get _canPlay =>
      widget.autoPlay &&
      _enabled &&
      _foreground &&
      !_reduced &&
      !_dragging &&
      !_moving;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _progress.addStatusListener(_onProgress);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _enabled = TickerMode.valuesOf(context).enabled;
    _restart();
  }

  @override
  void didUpdateWidget(covariant OxroCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.autoPlay != widget.autoPlay) _restart();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _restart();
    } else {
      _progress.stop();
      _zoom.stop();
      _entrance.stop();
    }
  }

  void _onProgress(AnimationStatus s) {
    if (s == AnimationStatus.completed && _canPlay) _go(_page + 1);
  }

  void _restart() {
    _progress.stop();
    _progress.value = 0;
    if (_reduced) {
      _entrance.value = 1;
      _zoom.value = 0;
    } else if (_enabled && _foreground) {
      _entrance.forward(from: 0);
      _zoom.forward(from: 0);
    }
    if (_canPlay) _progress.forward();
  }

  Future<void> _go(int target) async {
    if (!_pages.hasClients || _moving || _dragging) return;
    if (target == _page) {
      _restart();
      return;
    }
    _moving = true;
    _progress.stop();
    try {
      if (_reduced) {
        _pages.jumpToPage(target);
      } else {
        await _pages.animateToPage(
          target,
          duration: const Duration(milliseconds: 520),
          curve: const Cubic(.22, 1, .36, 1),
        );
      }
    } finally {
      if (mounted) {
        _moving = false;
        _restart();
      }
    }
  }

  void _select(int i) {
    int delta = i - _active;
    if (delta > 2) delta -= 5;
    if (delta < -2) delta += 5;
    _go(_page + delta);
  }

  bool _scroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _dragging = true;
      _progress.stop();
    }
    if (n is ScrollEndNotification && _dragging) {
      _dragging = false;
      _restart();
    }
    return false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progress.removeStatusListener(_onProgress);
    _progress.dispose();
    _entrance.dispose();
    _zoom.dispose();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MouseRegion(
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: Container(
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFE65100).withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                NotificationListener<ScrollNotification>(
                  onNotification: _scroll,
                  child: PageView.builder(
                    key: const ValueKey('food_banner_carousel'),
                    controller: _pages,
                    onPageChanged: (p) {
                      setState(() => _page = p);
                      if (!_dragging && !_moving) _restart();
                    },
                    itemBuilder: (context, i) =>
                        _slide(oxroPromos[i % 5], i == _page, i % 5),
                  ),
                ),
                if (_hover) ...[
                  Positioned(
                    left: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _arrow(
                        Icons.chevron_left,
                        'Previous slide',
                        () => _go(_page - 1),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _arrow(
                        Icons.chevron_right,
                        'Next slide',
                        () => _go(_page + 1),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            5,
            (i) => Semantics(
              button: true,
              selected: i == _active,
              label: 'Slide ${i + 1} of 5',
              child: GestureDetector(
                onTap: () => _select(i),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 9,
                  ),
                  child: AnimatedContainer(
                    duration: _reduced
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    width: i == _active ? 24 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: i == _active
                        ? AnimatedBuilder(
                            animation: _progress,
                            builder: (context, child) => FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: _reduced || !widget.autoPlay
                                  ? 1
                                  : _progress.value,
                              child: child,
                            ),
                            child: const ColoredBox(color: Color(0xFFFBBF24)),
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _arrow(IconData icon, String label, VoidCallback tap) => Tooltip(
    message: label,
    child: Material(
      color: const Color(0xCC2A1205),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: tap,
        child: SizedBox(
          width: 28,
          height: 28,
          child: Icon(icon, size: 20, color: const Color(0xFFFBBF24)),
        ),
      ),
    ),
  );
  Widget _slide(OxroPromo p, bool active, int real) {
    final photo = Image.asset(
      '${widget.assetDirectory}/${p.asset}',
      fit: BoxFit.cover,
      alignment: Alignment.center,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => ColoredBox(color: p.color),
    );
    return Container(
      key: ValueKey('food_banner_$real'),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7A3008), Color(0xFF3F1604)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 200,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 0.85,
                    colors: [
                      const Color(0xFFF59E0B).withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 6,
                  child: active
                      ? AnimatedBuilder(
                          animation: _entrance,
                          child: _copy(p, real),
                          builder: (_, child) {
                            final t = const Cubic(
                              .22,
                              1,
                              .36,
                              1,
                            ).transform(_entrance.value);
                            return Opacity(
                              opacity: t,
                              child: Transform.translate(
                                offset: Offset(0, 8 * (1 - t)),
                                child: child,
                              ),
                            );
                          },
                        )
                      : _copy(p, real),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 5,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 180,
                        maxHeight: 156,
                      ),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: _photoCard(p, active, photo),
                      ),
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

  Widget _copy(OxroPromo p, int real) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF59E0B),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 4,
            ),
          ],
        ),
        child: Text(
          p.badge.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF381400),
            fontWeight: FontWeight.w900,
            fontSize: 9.5,
            letterSpacing: 0.5,
            height: 1.1,
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        p.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w900,
          height: 1.15,
          letterSpacing: -0.4,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        p.subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.70),
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      const SizedBox(height: 12),
      _cta(p, real),
    ],
  );

  Widget _photoCard(OxroPromo p, bool active, Widget photo) {
    return _PressScale(
      onTap: widget.onPromoTap == null ? null : () => widget.onPromoTap!(p),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.20),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18.5),
          child: Stack(
            fit: StackFit.expand,
            children: [
              active
                  ? AnimatedBuilder(
                      animation: _zoom,
                      child: photo,
                      builder: (_, child) => Transform.scale(
                        scale: _reduced
                            ? 1
                            : 1 + .06 * Curves.easeOut.transform(_zoom.value),
                        child: child,
                      ),
                    )
                  : photo,
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.25),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.5),
                      width: 0.8,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bolt, color: Colors.amber, size: 11),
                      SizedBox(width: 2),
                      Text(
                        'FRESH',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontWeight: FontWeight.bold,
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
    );
  }

  Widget _cta(OxroPromo p, int real) => Semantics(
    button: true,
    label: p.action,
    child: _PressScale(
      key: ValueKey('banner_cta_$real'),
      onTap: widget.onPromoTap == null ? null : () => widget.onPromoTap!(p),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                p.action,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.black87,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_forward, size: 14, color: Colors.black87),
          ],
        ),
      ),
    ),
  );
}

class _PressScale extends StatefulWidget {
  const _PressScale({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1,
        duration: reduce ? Duration.zero : const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
