import 'package:flutter/material.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/features/bag/presentation/screens/bag_screen.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/dineout_screen.dart';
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

  static const double _barH = 62;
  static const double _lift = 22;
  static const double _shadowPad = 2;
  static const double _stackH = _barH + _lift + _shadowPad;
  static const double _cartSize = 58;

  static const _orange = Color(0xFFFF7900);
  static const _brightOrange = Color(0xFFFF9A24);
  static const _royalBlue = Color(0xFF1746C8);
  static const _deepBlue = Color(0xFF102F83);

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.paddingOf(context).bottom;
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
                      gradient: const LinearGradient(
                        colors: [_orange, _brightOrange, _royalBlue, _deepBlue],
                        stops: [0.0, 0.35, 0.7, 1.0],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: Colors.white24, width: 1),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x55000000),
                          blurRadius: 24,
                          offset: Offset(0, 10),
                        ),
                        BoxShadow(
                          color: Color(0x33FF7900),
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
                      ),
                      _NavItem(
                        key: const ValueKey('nav_favorite'),
                        label: 'Favorite',
                        icon: Icons.favorite_rounded,
                        selected: currentIndex == 1,
                        onTap: () => onTap(1),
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
                        ),
                      ),
                      _NavItem(
                        key: const ValueKey('nav_chat'),
                        label: 'Chat',
                        icon: Icons.chat_bubble_rounded,
                        selected: currentIndex == 4,
                        onTap: () => onTap(4),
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
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 22, color: Colors.white),
                if (badge > 0)
                  Positioned(
                    right: -12,
                    top: -6,
                    child: Container(
                      key: const ValueKey('dining_badge_count'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFFF7900),
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        badge > 9 ? '9+' : '$badge',
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          height: 1.1,
                          color: Color(0xFFFF7900),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: Colors.white,
              ),
            ),
            if (selected)
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 14,
                height: 2,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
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
          Container(
            key: const ValueKey('nav_cart_button'),
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFFFF7900), Color(0xFF1746C8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x55000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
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
      height: visible ? 86 + bottomPad : 0,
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
