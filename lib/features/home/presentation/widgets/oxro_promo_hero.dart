import 'package:flutter/material.dart';

class OxroPromo {
  const OxroPromo({
    required this.id,
    required this.asset,
    required this.badge,
    required this.title,
    required this.highlight,
    required this.subtitle,
    required this.action,
    required this.colors,
    required this.orbs,
  });

  final String id;
  final String asset;
  final String badge;
  final String title;
  final String highlight;
  final String subtitle;
  final String action;
  final List<Color> colors;
  final List<Color> orbs;
}

const oxroPromos = <OxroPromo>[
  OxroPromo(
    id: 'breakfast',
    asset: '01_breakfast.webp',
    badge: 'MORNING FAVOURITES',
    title: 'Hot Breakfast',
    highlight: 'Anytime.',
    subtitle: 'Dosa, vada & filter coffee.',
    action: 'Order Breakfast',
    colors: [Color(0xFF040D24), Color(0xFF0B2A6B), Color(0xFF1D63D8)],
    orbs: [Color(0xFF1D63D8), Color(0xFF0EA5E9)],
  ),
  OxroPromo(
    id: 'chicken',
    asset: '04_crispy_chicken.webp',
    badge: 'GOLDEN & CRISPY',
    title: 'Big Crunch.',
    highlight: 'Bold Flavour.',
    subtitle: 'Your crispy chicken favourites.',
    action: 'Order Chicken',
    colors: [Color(0xFF240B04), Color(0xFF7C2D12), Color(0xFFD97706)],
    orbs: [Color(0xFFF97316), Color(0xFFF59E0B)],
  ),
  OxroPromo(
    id: 'combos',
    asset: '05_meal_box.webp',
    badge: 'MEAL BOX',
    title: 'Your Next',
    highlight: 'Meal Awaits.',
    subtitle: 'Discover delicious food combos.',
    action: 'Explore Combos',
    colors: [Color(0xFF042419), Color(0xFF065F46), Color(0xFF0D9488)],
    orbs: [Color(0xFF10B981), Color(0xFF14B8A6)],
  ),
];

class OxroPromoHero extends StatefulWidget {
  const OxroPromoHero({
    super.key,
    this.header,
    this.onPromoTap,
    this.onSlideChanged,
    this.autoPlay = true,
    this.slideDuration = const Duration(milliseconds: 4200),
  });
  final Widget? header;
  final ValueChanged<OxroPromo>? onPromoTap;
  final ValueChanged<OxroPromo>? onSlideChanged;
  final bool autoPlay;
  final Duration slideDuration;
  @override
  State<OxroPromoHero> createState() => _OxroPromoHeroState();
}

class _OxroPromoHeroState extends State<OxroPromoHero>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const _startPage = 3000;
  late final PageController _pages;
  late final AnimationController _progress;
  late final AnimationController _ambient;
  int _page = _startPage;
  bool _dragging = false;
  bool _foreground = true;
  bool _reduceMotion = false;
  bool _enabled = true;
  bool _changing = false;
  int get _index => _page % oxroPromos.length;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pages = PageController(initialPage: _startPage);
    _progress = AnimationController(vsync: this, duration: widget.slideDuration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed &&
            mounted &&
            widget.autoPlay &&
            _foreground &&
            _enabled &&
            !_dragging &&
            !_reduceMotion &&
            !_changing) {
          _move(_page + 1);
        }
      });
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _enabled = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didUpdateWidget(covariant OxroPromoHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slideDuration != widget.slideDuration) {
      _progress.duration = widget.slideDuration;
    }
    _sync();
  }

  void _sync({bool restart = false}) {
    if (_foreground && _enabled && !_reduceMotion) {
      if (!_ambient.isAnimating) _ambient.repeat(reverse: true);
    } else {
      _ambient.stop();
    }
    if (restart) _progress.value = 0;
    if (widget.autoPlay &&
        _foreground &&
        _enabled &&
        !_dragging &&
        !_reduceMotion &&
        !_changing) {
      if (_progress.isCompleted) _progress.value = 0;
      _progress.forward();
    } else {
      _progress.stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  Future<void> _move(int page) async {
    if (!_pages.hasClients || _changing || page < 0) return;
    _changing = true;
    _progress.stop();
    try {
      if (_reduceMotion) {
        _pages.jumpToPage(page);
      } else {
        await _pages.animateToPage(
          page,
          duration: const Duration(milliseconds: 520),
          curve: const Cubic(.22, 1, .36, 1),
        );
      }
    } finally {
      _changing = false;
      if (mounted) _sync(restart: true);
    }
  }

  void _select(int index) {
    if (index == _index) {
      _sync(restart: true);
      return;
    }
    final delta = (index - _index + oxroPromos.length) % oxroPromos.length;
    _move(_page + (delta == 2 ? -1 : delta));
  }

  bool _scroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _dragging = true;
      _progress.stop();
    } else if (notification is ScrollEndNotification && _dragging) {
      _dragging = false;
      _sync(restart: true);
    }
    return false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pages.dispose();
    _progress.dispose();
    _ambient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slide = oxroPromos[_index];
    return AnimatedContainer(
      duration: _reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: slide.colors,
          stops: const [0, .52, 1],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _ambient,
                builder: (context, child) => CustomPaint(
                  painter: _GlowPainter(_ambient.value, slide.orbs),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.header != null) ...[
                  widget.header!,
                  const SizedBox(height: 16),
                ],
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x40000000),
                        blurRadius: 14,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Stack(
                        children: [
                          NotificationListener<ScrollNotification>(
                            onNotification: _scroll,
                            child: PageView.builder(
                              key: const ValueKey('food_banner_carousel'),
                              controller: _pages,
                              onPageChanged: (page) {
                                setState(() => _page = page);
                                _sync(restart: true);
                                widget.onSlideChanged?.call(oxroPromos[_index]);
                              },
                              itemBuilder: (context, page) {
                                final real = page % oxroPromos.length;
                                return _BannerCard(
                                  slide: oxroPromos[real],
                                  index: real,
                                  onTap: widget.onPromoTap == null
                                      ? null
                                      : () => widget.onPromoTap!(
                                          oxroPromos[real],
                                        ),
                                );
                              },
                            ),
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: const Color(0x26FFFFFF),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 8,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0x73000000),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: const Color(0x26FFFFFF),
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: List.generate(oxroPromos.length, (
                                    i,
                                  ) {
                                    final active = i == _index;
                                    return Semantics(
                                      button: true,
                                      selected: active,
                                      label:
                                          'Slide ${i + 1} of ${oxroPromos.length}',
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => _select(i),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                            vertical: 3,
                                          ),
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 380,
                                            ),
                                            width: active ? 18 : 5,
                                            height: 4,
                                            decoration: BoxDecoration(
                                              color: const Color(0x6BFFFFFF),
                                              borderRadius:
                                                  BorderRadius.circular(99),
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: active
                                                ? AnimatedBuilder(
                                                    animation: _progress,
                                                    builder: (context, child) =>
                                                        FractionallySizedBox(
                                                          alignment: Alignment
                                                              .centerLeft,
                                                          widthFactor:
                                                              widget.autoPlay &&
                                                                  !_reduceMotion
                                                              ? _progress.value
                                                              : 1,
                                                          child:
                                                              const ColoredBox(
                                                                color: Colors
                                                                    .white,
                                                              ),
                                                        ),
                                                  )
                                                : null,
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ),
                            ),
                          ),
                        ],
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
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({required this.slide, required this.index, this.onTap});
  final OxroPromo slide;
  final int index;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => ColoredBox(
    key: ValueKey('food_banner_$index'),
    color: slide.colors.first,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/banners/${slide.asset}',
          fit: BoxFit.contain,
          alignment: Alignment.center,
          gaplessPlayback: true,
          excludeFromSemantics: true,
        ),
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0x66000000),
                  Color(0x26000000),
                  Colors.transparent,
                ],
                stops: [0, .28, .55],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
          ),
        ),
        FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: 358,
            height: 201.375,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 0, 34),
                child: SizedBox(
                  width: 170,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x26FFFFFF),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: const Color(0x33FFFFFF)),
                        ),
                        child: Text(
                          slide.badge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: .45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          text: '${slide.title}\n',
                          children: [
                            TextSpan(
                              text: slide.highlight,
                              style: const TextStyle(color: Color(0xFFFFA328)),
                            ),
                          ],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          height: 1.1,
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        slide.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xD9FFFFFF),
                          fontSize: 10.5,
                          height: 1.2,
                        ),
                      ),
                      const Spacer(),
                      Semantics(
                        button: true,
                        label: slide.action,
                        child: Material(
                          key: ValueKey('banner_cta_$index'),
                          color: const Color(0xFFFF8A24),
                          borderRadius: BorderRadius.circular(99),
                          child: InkWell(
                            onTap: onTap,
                            borderRadius: BorderRadius.circular(99),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 112,
                                    ),
                                    child: Text(
                                      slide.action,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFF040D24),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.arrow_forward,
                                    size: 12,
                                    color: Color(0xFF040D24),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter(this.t, this.colors);
  final double t;
  final List<Color> colors;
  @override
  void paint(Canvas canvas, Size size) {
    void orb(Offset center, double radius, Color color) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: .35), color.withValues(alpha: 0)],
        ).createShader(rect);
      canvas.drawCircle(center, radius, paint);
    }

    orb(Offset(35 + 18 * t, 10 - 12 * t), 120 + 10 * t, colors[0]);
    orb(
      Offset(size.width - 25 - 16 * t, size.height - 8 + 10 * t),
      140 + 12 * t,
      colors[1],
    );
  }

  @override
  bool shouldRepaint(covariant _GlowPainter oldDelegate) =>
      t != oldDelegate.t || colors != oldDelegate.colors;
}
