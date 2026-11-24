import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

// Native Flutter conversion of the supplied five-tab HTML dock.
const _navy = Color(0xFF0A2472);
const _inactive = Color(0xFF78716C);
const _charcoal = Color(0xFF27272A);
const _orange = Color(0xFFFF5A1F);
const _labels = ['Food', 'Dining', 'Orders', 'Offers', 'OXRO AI'];
const _navKeys = [
  'nav_food',
  'nav_dining',
  'nav_orders',
  'nav_offers',
  'nav_ai',
];
const _defaultAiIcon = 'assets/icons/oxro_ai.png';
const _tabSvgs = <List<String>>[
  [
    r'''<svg fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.8" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
<path d="M4 12h16a8 8 0 0 1-16 0Z"></path>
<path d="M7 19h10"></path>
<path d="M9 5.5c0 1 .8 1.5.8 2.5"></path>
<path d="M12 4.5c0 1 .8 1.5.8 2.5"></path>
<path d="M15 5.5c0 1 .8 1.5.8 2.5"></path>
</svg>''',
    r'''<svg fill="currentColor" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
<path d="M3.25 11.5a.75.75 0 0 1 .75-.75h16a.75.75 0 0 1 .75.75 8.75 8.75 0 0 1-17.5 0Z"></path>
<rect height="1.8" rx="0.9" width="11" x="6.5" y="19"></rect>
<path d="M9 5.5c0 .9.75 1.4.75 2.3" fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.7"></path>
<path d="M12 4.5c0 .9.75 1.4.75 2.3" fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.7"></path>
<path d="M15 5.5c0 .9.75 1.4.75 2.3" fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.7"></path>
</svg>''',
  ],
  [
    r'''<svg fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.8" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
<path d="M6.5 3.5v6.2a2.5 2.5 0 0 0 5 0V3.5"></path>
<path d="M9 3.5v17"></path>
<path d="M16.5 3.5c1.7 0 2.8 1.4 2.8 3.6 0 1.8-.9 3.1-2.3 3.4V20.5"></path>
<path d="M17 3.5v17"></path>
</svg>''',
    r'''<svg fill="currentColor" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
<path d="M6 3.5a.85.85 0 0 1 .85.85v4.4h1.3v-4.4a.85.85 0 0 1 1.7 0v4.4h1.3v-4.4a.85.85 0 0 1 1.7 0v5.1a3.45 3.45 0 0 1-2.6 3.34V20.5a.9.9 0 0 1-1.8 0v-7.71A3.45 3.45 0 0 1 6 9.45v-5.1A.85.85 0 0 1 6 3.5Z"></path>
<path d="M16.6 3.2c2.1 0 3.4 1.7 3.4 4.1 0 2-.95 3.45-2.35 3.9V20.5a.9.9 0 0 1-1.8 0V4.1a.9.9 0 0 1 .75-.9Z"></path>
</svg>''',
  ],
  [
    r'''<svg fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.8" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
<path d="M5 8h14l1 11.5a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 19.5L5 8Z"></path>
<path d="M8.5 8V6a3.5 3.5 0 0 1 7 0v2"></path>
<path d="M9.5 14.2l1.8 1.8 3.4-3.6"></path>
</svg>''',
    r'''<svg fill="currentColor" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
<path d="M12 2a4 4 0 0 0-4 4v1.5H5a1 1 0 0 0-1 .91l-1 11.5A2.5 2.5 0 0 0 5.5 22.5h13a2.5 2.5 0 0 0 2.5-2.59l-1-11.5a1 1 0 0 0-1-.91h-3V6a4 4 0 0 0-4-4Zm2.2 5.5H9.8V6a2.2 2.2 0 1 1 4.4 0v1.5Zm1.15 4.85a.9.9 0 0 1 0 1.27l-3.7 3.7a.9.9 0 0 1-1.27 0l-1.75-1.75a.9.9 0 1 1 1.27-1.27l1.12 1.11 3.06-3.06a.9.9 0 0 1 1.27 0Z"></path>
</svg>''',
  ],
  [
    r'''<svg fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.8" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
<path d="M20.59 13.41l-7.17 7.17a2 2 0 0 1-2.83 0L3 13V4a1 1 0 0 1 1-1h9l7.59 7.59a2 2 0 0 1 0 2.82Z"></path>
<circle cx="8" cy="8" fill="currentColor" r="1.35" stroke="none"></circle>
</svg>''',
    r'''<svg fill="currentColor" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
<path d="M12.59 2.59A2 2 0 0 1 14 3.17l7.42 7.42a2.5 2.5 0 0 1 0 3.54l-6.29 6.29a2.5 2.5 0 0 1-3.54 0L4.17 13A2 2 0 0 1 3.59 11.59V4.5a2 2 0 0 1 2-2h7Zm-4.59 4a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3Z"></path>
</svg>''',
  ],
];
const _cartSvg =
    r'''<svg fill="none" height="15" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" viewBox="0 0 24 24" width="15" xmlns="http://www.w3.org/2000/svg">
<circle cx="9" cy="20" fill="currentColor" r="1.4" stroke="none"></circle>
<circle cx="17.5" cy="20" fill="currentColor" r="1.4" stroke="none"></circle>
<path d="M2.5 3.5h2.6l2.1 10.5a1.5 1.5 0 0 0 1.47 1.2h8.6a1.5 1.5 0 0 0 1.46-1.15l1.27-5.55H6.2"></path>
</svg>''';
const _chevronSvg =
    r'''<svg fill="none" height="12" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2.8" viewBox="0 0 24 24" width="12" xmlns="http://www.w3.org/2000/svg">
<path d="M9 18l6-6-6-6"></path>
</svg>''';
const _dismissSvg =
    r'''<svg fill="none" height="10" stroke="currentColor" stroke-linecap="round" stroke-width="2.6" viewBox="0 0 24 24" width="10" xmlns="http://www.w3.org/2000/svg">
<path d="M18 6L6 18M6 6l12 12"></path>
</svg>''';

Widget _svg(String source, Color color, double size) {
  final argb = color.toARGB32().toRadixString(16).padLeft(8, '0');
  final hex = argb.substring(2);
  return SvgPicture.string(
    source.replaceAll('currentColor', '#$hex'),
    width: size,
    height: size,
  );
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
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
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

class _DockTabState extends State<_DockTab> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final color = selected ? _navy : _inactive;
    final index = widget.index;
    return Semantics(
      button: true,
      selected: selected,
      label: _labels[index],
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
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
                selected ? _navy.withValues(alpha: .06) : Colors.transparent,
                _navy.withValues(alpha: 0),
              ],
              stops: const [0, .72],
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
                    width: 24,
                    height: 3,
                    decoration: const BoxDecoration(
                      color: _navy,
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(4),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x4D0A2472),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 10, 2, 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      scale: _pressed ? .9 : 1,
                      curve: Curves.easeOutBack,
                      duration: const Duration(milliseconds: 220),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        width: 44,
                        height: 30,
                        transform: Matrix4.translationValues(
                          0,
                          selected ? -1 : 0,
                          0,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFFEDF1FB)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? _navy.withValues(alpha: .14)
                                : Colors.transparent,
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            AnimatedScale(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutBack,
                              scale: selected ? 1.06 : 1,
                              child: index == 4
                                  ? Image(
                                      image:
                                          widget.aiIcon ??
                                          const AssetImage(_defaultAiIcon),
                                      width: 26,
                                      height: 26,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) => const Icon(
                                        Icons.smart_toy_outlined,
                                        size: 26,
                                        color: _navy,
                                      ),
                                    )
                                  : _svg(
                                      _tabSvgs[index][selected ? 1 : 0],
                                      color,
                                      21,
                                    ),
                            ),
                            if (index == 3 && widget.showOfferDot)
                              Positioned(
                                top: 3,
                                right: 8,
                                child: Container(
                                  key: const ValueKey('nav_offers_badge'),
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xFF10B981),
                                    border: Border.all(
                                      width: 1.5,
                                      color: selected
                                          ? const Color(0xFFEFF6FF)
                                          : Colors.white,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x7310B981),
                                        blurRadius: 4,
                                        offset: Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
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
                                color: color,
                              ),
                      child: Text(
                        _labels[index],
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
    final amount = widget.total % 1 == 0
        ? widget.total.toStringAsFixed(0)
        : widget.total.toStringAsFixed(2);
    return AnimatedScale(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutBack,
      scale: _pressed ? .96 : 1,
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
              bottom: -4,
              child: Transform.rotate(
                angle: .7853981634,
                child: Container(width: 8, height: 8, color: _charcoal),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(6, 5, 8, 5),
              decoration: BoxDecoration(
                color: _charcoal,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: .1)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x2E181411),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Color(0x1A181411),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ],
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
                        child: _svg(_cartSvg, Colors.white, 15),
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
                            border: Border.all(color: _charcoal, width: 1.5),
                          ),
                          child: Text(
                            '${widget.count}',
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
                  _svg(_chevronSvg, const Color(0xFFFF8A5B), 12),
                  if (widget.onDismiss != null) ...[
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: 'Dismiss cart preview',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onDismiss,
                        child: Container(
                          width: 18,
                          height: 18,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .12),
                            shape: BoxShape.circle,
                          ),
                          child: _svg(_dismissSvg, const Color(0xFFD4D4D8), 10),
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
