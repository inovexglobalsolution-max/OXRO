import 'package:flutter/material.dart';

import 'package:oxro/app/widgets/video_banner.dart';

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
    required this.actionColor,
    this.actionText = Colors.white,
    this.videoAsset,
    this.posterAsset,
  });

  final String id, asset, badge, title, subtitle, action;
  final Color color,
      badgeColor,
      badgeText,
      subtitleColor,
      actionColor,
      actionText;
  final String? videoAsset;
  final String? posterAsset;
}

const oxroPromos = <OxroPromo>[
  OxroPromo(
    id: 'biryani_video',
    asset: 'oxro_biryani_poster.jpg',
    badge: 'FRESHLY MADE',
    title: 'Biryani made\nwith love',
    subtitle: 'Cooked with care. Packed by OXRO.',
    action: 'Order Biryani',
    color: Color(0xFF2A1C18),
    badgeColor: Color(0xFFF59E0B),
    badgeText: Color(0xFF261814),
    subtitleColor: Color(0xFFFFF5F0),
    actionColor: Color(0xFFF59E0B),
    actionText: Color(0xFF261814),
    videoAsset: 'assets/banners/oxro_biryani_promo.mp4',
    posterAsset: 'assets/banners/oxro_biryani_poster.jpg',
  ),
  OxroPromo(
    id: 'feast',
    asset: 'banner_group_feast.jpg',
    badge: 'FEAST TOGETHER',
    title: 'Royal Feast Box',
    subtitle: 'Big flavours. Made for sharing.',
    action: 'Explore Menu',
    color: Color(0xFF2A1C18),
    badgeColor: Color(0xFFF9F9F9),
    badgeText: Color(0xFF261814),
    subtitleColor: Color(0xFFFFF5F0),
    actionColor: Color(0xFFD97706),
  ),
  OxroPromo(
    id: 'prime',
    asset: 'banner_oxro_prime.jpg',
    badge: 'SPECIAL OFFER',
    title: 'Flat 40% Off',
    subtitle: 'Pizza & pasta • Code OXRO40',
    action: 'Order Now',
    color: Color(0xFF002E69),
    badgeColor: Color(0xFFF59E0B),
    badgeText: Color(0xFF261814),
    subtitleColor: Color(0xFFFFF5F0),
    actionColor: Colors.white,
    actionText: Color(0xFF0051AF),
  ),
];

class OxroCarousel extends StatefulWidget {
  const OxroCarousel({
    super.key,
    this.onPromoTap,
    this.height = 0,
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
  static const _initial = 3000;
  static const _slideDuration = Duration(milliseconds: 4200);

  final PageController _pages = PageController(initialPage: _initial);
  late final AnimationController _progress = AnimationController(
    duration: _slideDuration,
    vsync: this,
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
    }
  }

  void _onProgress(AnimationStatus status) {
    if (status == AnimationStatus.completed && _canPlay) {
      _go(_page + 1);
    }
  }

  void _restart() {
    _progress
      ..stop()
      ..duration = _slideDuration
      ..value = 0;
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
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    } finally {
      if (mounted) {
        _moving = false;
        _restart();
      }
    }
  }

  void _select(int index) {
    final count = oxroPromos.length;
    var delta = index - _active;
    if (delta > count ~/ 2) delta -= count;
    if (delta < -(count ~/ 2)) delta += count;
    _go(_page + delta);
  }

  bool _scroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _dragging = true;
      _progress.stop();
    }
    if (notification is ScrollEndNotification && _dragging) {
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
          child: LayoutBuilder(
            builder: (context, constraints) {
              final height = widget.height > 0
                  ? widget.height
                  : (constraints.maxWidth * 9 / 16).clamp(150.0, 220.0);
              return Container(
                height: height,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFF2A1C18),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFF59413A)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    NotificationListener<ScrollNotification>(
                      onNotification: _scroll,
                      child: PageView.builder(
                        key: const ValueKey('food_banner_carousel'),
                        controller: _pages,
                        onPageChanged: (page) {
                          setState(() => _page = page);
                          if (!_dragging && !_moving) _restart();
                        },
                        itemBuilder: (context, page) {
                          final real = page % oxroPromos.length;
                          return _slide(oxroPromos[real], real);
                        },
                      ),
                    ),
                    if (_hover) ...[
                      Positioned(
                        left: 4,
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
                        right: 4,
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
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(oxroPromos.length, (index) {
            final selected = index == _active;
            return Semantics(
              button: true,
              selected: selected,
              label: 'Slide ${index + 1} of ${oxroPromos.length}',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _select(index),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: AnimatedContainer(
                    duration: _reduced
                        ? Duration.zero
                        : const Duration(milliseconds: 140),
                    width: selected ? 28 : 8,
                    height: 6,
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFF0051AF)
                          : const Color(0xFFE1BFB5),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _arrow(IconData icon, String label, VoidCallback tap) => Tooltip(
    message: label,
    child: Material(
      color: const Color(0x991D100C),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: tap,
        child: SizedBox(
          width: 28,
          height: 28,
          child: Icon(icon, size: 19, color: const Color(0xFFF7DDD6)),
        ),
      ),
    ),
  );

  Widget _slide(OxroPromo promo, int real) {
    final isVideo = promo.videoAsset != null;
    return Container(
      key: ValueKey('food_banner_$real'),
      decoration: BoxDecoration(color: promo.color),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (isVideo)
            VideoBanner(
              asset: promo.videoAsset!,
              fallbackAsset: promo.posterAsset ?? promo.asset,
              fit: BoxFit.contain,
              play: _active == real && !_reduced,
            )
          else
            Image.asset(
              '${widget.assetDirectory}/${promo.asset}',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => ColoredBox(color: promo.color),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: isVideo ? Alignment.topCenter : Alignment.centerRight,
                end: isVideo ? Alignment.bottomCenter : Alignment.centerLeft,
                colors: isVideo
                    ? const [
                        Color(0x66000000),
                        Color(0x18000000),
                        Colors.transparent,
                      ]
                    : [Colors.transparent, const Color(0xB31D100C)],
                stops: isVideo ? const [0, 0.48, 1] : const [0, 1],
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth * (isVideo ? 0.54 : 0.57))
                  .clamp(150.0, 280.0);
              return Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: width.toDouble(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 0, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _pill(promo),
                            const SizedBox(height: 5),
                            Text(
                              promo.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                height: 1.12,
                                letterSpacing: -0.2,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFF7DDD6),
                                shadows: [
                                  Shadow(color: Colors.black54, blurRadius: 6),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              promo.subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                height: 1.3,
                                color: promo.subtitleColor,
                                shadows: const [
                                  Shadow(color: Colors.black54, blurRadius: 5),
                                ],
                              ),
                            ),
                          ],
                        ),
                        _cta(promo, real),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _pill(OxroPromo promo) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: promo.badgeColor,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      promo.badge,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
        color: promo.badgeText,
      ),
    ),
  );

  Widget _cta(OxroPromo promo, int real) => Semantics(
    button: true,
    label: promo.action,
    child: _PressScale(
      key: ValueKey('banner_cta_$real'),
      onTap: widget.onPromoTap == null ? null : () => widget.onPromoTap!(promo),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: promo.actionColor,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                promo.action,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: promo.actionText,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.arrow_forward, size: 13, color: promo.actionText),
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

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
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
