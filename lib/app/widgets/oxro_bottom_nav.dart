import 'package:flutter/material.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/features/bag/presentation/screens/bag_screen.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/dineout_screen.dart';
import 'package:oxro/features/offers/data/offer_store.dart';
import 'package:oxro/app/widgets/add_button.dart';
import 'package:oxro/features/home/presentation/screens/home_screen.dart';

class OxroBottomNav extends StatelessWidget {
  const OxroBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const double _barH = 68;
  static const double _lift = 22;
  static const double _shadowPad = 2;
  static const double _stackH = _barH + _lift + _shadowPad;
  static const double _cartSize = 58;

  static const Color _blue = OxroColors.authBlue;
  static const Color _barGlow = Color(0x330B5CAB);

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Container(
      key: const ValueKey('oxro_bottom_nav'),
      padding: EdgeInsets.fromLTRB(14, 0, 14, 6 + bottomPad),
      color: Colors.transparent,
      child: SizedBox(
        height: _stackH,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slot = constraints.maxWidth / 5;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: _barH,
                  child: Container(
                    key: const ValueKey('nav_bar'),
                    decoration: BoxDecoration(
                      color: _blue,
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: Colors.white24, width: 1),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x55000000),
                          blurRadius: 24,
                          offset: Offset(0, 10),
                        ),
                        BoxShadow(
                          color: _barGlow,
                          blurRadius: 30,
                          spreadRadius: -6,
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: _barH,
                  child: Row(
                    children: [
                      _NavItem(
                        key: const ValueKey('nav_home'),
                        label: 'Home',
                        icon: Icons.home_rounded,
                        selected: currentIndex == 0,
                        onTap: () => onTap(0),
                        reduceMotion: reduceMotion,
                      ),
                      _NavItem(
                        key: const ValueKey('nav_ai'),
                        label: 'OXRO AI',
                        icon: Icons.auto_awesome_rounded,
                        selected: currentIndex == 1,
                        onTap: () => onTap(1),
                        reduceMotion: reduceMotion,
                      ),
                      const Expanded(child: SizedBox()),
                      ListenableBuilder(
                        listenable: ReservationStore.instance,
                        builder: (context, _) => _NavItem(
                          key: const ValueKey('nav_dining'),
                          label: 'Dining',
                          icon: Icons.restaurant_rounded,
                          selected: currentIndex == 3,
                          onTap: () => onTap(3),
                          badge: ReservationStore.instance.activeCount,
                          badgeKey: const ValueKey('dining_badge_count'),
                          reduceMotion: reduceMotion,
                        ),
                      ),
                      ListenableBuilder(
                        listenable: OfferStore.instance,
                        builder: (context, _) => _NavItem(
                          key: const ValueKey('nav_offers'),
                          label: 'Offers',
                          icon: Icons.local_offer_rounded,
                          selected: currentIndex == 4,
                          onTap: () => onTap(4),
                          badge: OfferStore.instance.unreadCount,
                          badgeKey: const ValueKey('nav_offers_badge'),
                          reduceMotion: reduceMotion,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: slot * 2 + slot / 2 - _cartSize / 2,
                  top: 4,
                  width: _cartSize,
                  height: _cartSize,
                  child: _NavCart(
                    selected: currentIndex == 2,
                    onTap: () => onTap(2),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.badge = 0,
    this.badgeKey,
    this.reduceMotion = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final int badge;
  final Key? badgeKey;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            decoration: const BoxDecoration(color: Colors.transparent),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedScale(
                      scale: selected ? 1.1 : 1.0,
                      duration: duration,
                      curve: Curves.easeOutBack,
                      child: Icon(
                        icon,
                        size: 24,
                        color: Colors.white.withValues(
                          alpha: selected ? 1.0 : 0.82,
                        ),
                      ),
                    ),
                    if (badge > 0)
                      Positioned(
                        right: -11,
                        top: -6,
                        child: AnimatedScale(
                          scale: 1,
                          duration: duration,
                          child: Container(
                            key: badgeKey,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: OxroColors.authBlue,
                                width: 1.5,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x33000000),
                                  blurRadius: 4,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Text(
                              badge > 9 ? '9+' : '$badge',
                              style: const TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                                height: 1.1,
                                color: OxroColors.royalBlue,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                AnimatedDefaultTextStyle(
                  duration: duration,
                  curve: Curves.easeOut,
                  style: TextStyle(
                    fontSize: 9.5,
                    height: 1.1,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                    color: Colors.white.withValues(alpha: selected ? 1 : 0.82),
                    letterSpacing: 0.1,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _NavCart extends StatelessWidget {
  const _NavCart({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('nav_cart'),
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            key: const ValueKey('nav_cart_button'),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: OxroColors.royalBlue,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
                if (selected)
                  const BoxShadow(
                    color: Color(0x660B5CAB),
                    blurRadius: 22,
                    spreadRadius: 2,
                  ),
              ],
            ),
            child: const Icon(
              Icons.shopping_cart_rounded,
              size: 24,
              color: Colors.white,
            ),
          ),
          const Positioned(right: -2, top: -2, child: BagBadge()),
        ],
      ),
    );
  }
}

void handleShopNav(BuildContext context, int i) {
  switch (i) {
    case 2:
      pushScreen(
        context,
        BagScreen(onShopNow: () => Navigator.of(context).maybePop()),
      );
      return;
    case 3:
      pushScreen(context, const DineoutScreen());
      return;
    default:
      // If a Home route exists below us, pop back to it — the customer keeps
      // their scroll offset. Otherwise (cold-start-less stacks, e.g. tests)
      // swap a fresh Home in.
      final nav = Navigator.of(context);
      var hasHome = false;
      nav.popUntil((route) {
        if (route.settings.name == '/home') {
          hasHome = true;
          return true;
        }
        return route.isFirst;
      });
      if (!hasHome) {
        replaceAllWith(context, const HomeScreen(), name: '/home');
      }
  }
}

class HideableOxroBottomNav extends StatelessWidget {
  const HideableOxroBottomNav({
    super.key,
    required this.visible,
    required this.currentIndex,
    required this.onTap,
  });

  final bool visible;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      height: visible ? 92 + bottomPad : 0,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.bottomCenter,
          maxHeight: 120,
          child: OxroBottomNav(currentIndex: currentIndex, onTap: onTap),
        ),
      ),
    );
  }
}

/// Reusable hide-on-scroll logic
mixin AutoHideNavState<T extends StatefulWidget> on State<T> {
  bool navVisible = true;
  // ignore: unused_field
  dynamic _navTimer;
  bool handleNavScroll(dynamic n) => false;
  void cancelNavTimer() {}
}

class ClipHardEdge extends StatelessWidget {
  const ClipHardEdge({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRect(child: child);
}
