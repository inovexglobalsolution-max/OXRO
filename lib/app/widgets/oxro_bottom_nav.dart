import 'package:flutter/material.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/features/ai/presentation/screens/ai_chat_screen.dart';
import 'package:oxro/features/bag/presentation/screens/bag_screen.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/dineout/presentation/screens/dineout_screen.dart';
import 'package:oxro/features/home/presentation/screens/home_screen.dart';
import 'package:oxro/features/offers/data/offer_store.dart';
import 'package:oxro/features/offers/presentation/screens/offers_screen.dart';
import 'package:oxro/features/orders/presentation/screens/orders_screen.dart';

import 'oxro_bottom_bar.dart';

class OxroBottomNav extends StatelessWidget {
  const OxroBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.onCartTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback? onCartTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: CartStore.instance,
      builder: (context, _) => ListenableBuilder(
        listenable: OfferStore.instance,
        builder: (context, _) => OxroBottomBar(
          selectedIndex: currentIndex,
          onTabChanged: onTap,
          cartCount: CartStore.instance.count,
          cartTotal: CartStore.instance.totalPrice,
          showOfferDot: OfferStore.instance.unreadCount > 0,
          onCartTap: onCartTap ?? () => _openBag(context),
        ),
      ),
    );
  }
}

void _openBag(BuildContext context) {
  pushScreen(
    context,
    BagScreen(onShopNow: () => Navigator.of(context).maybePop()),
  );
}

void handleShopNav(BuildContext context, int i) {
  switch (i) {
    case 1:
      pushScreen(context, const DineoutScreen());
      return;
    case 2:
      pushScreen(
        context,
        OrdersScreen(
          onShopNow: () => Navigator.of(context).maybePop(),
          onBag: () => _openBag(context),
        ),
      );
      return;
    case 3:
      pushScreen(context, const OffersScreen());
      return;
    case 4:
      pushScreen(context, const AiChatScreen());
      return;
    default:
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

class HideableOxroBottomNav extends StatefulWidget {
  const HideableOxroBottomNav({
    super.key,
    required this.visible,
    required this.currentIndex,
    required this.onTap,
    this.onCartTap,
    this.showCartPreview = true,
  });

  final bool visible;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback? onCartTap;
  final bool showCartPreview;

  @override
  State<HideableOxroBottomNav> createState() => _HideableOxroBottomNavState();
}

class _HideableOxroBottomNavState extends State<HideableOxroBottomNav> {
  bool _cartDismissed = false;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    return ListenableBuilder(
      listenable: CartStore.instance,
      builder: (context, _) {
        final count = CartStore.instance.count;
        final hasCart = count > 0 && !_cartDismissed;
        return ListenableBuilder(
          listenable: OfferStore.instance,
          builder: (context, _) => AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            // OverflowBox minHeight inherits this tight height, so its
            // maxHeight must include bottomPad too — else min > max
            // once the system inset exceeds the slack (150-124=26).
            height: widget.visible ? (hasCart ? 126 : 92) + bottomPad : 0,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.bottomCenter,
                maxHeight: (hasCart ? 150 : 110) + bottomPad,
                child: OxroBottomBar(
                  key: const ValueKey('oxro_bottom_nav'),
                  selectedIndex: widget.currentIndex,
                  onTabChanged: widget.onTap,
                  cartCount: count,
                  cartTotal: CartStore.instance.totalPrice,
                  showCartPreview: hasCart && widget.showCartPreview,
                  showOfferDot: OfferStore.instance.unreadCount > 0,
                  onCartTap: widget.onCartTap ?? () => _openBag(context),
                  onCartDismiss: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Clear Cart?'),
                        content: const Text(
                          'Are you sure you want to remove all items from your cart?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Yes'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      CartStore.instance.clear();
                      if (mounted) setState(() => _cartDismissed = false);
                    }
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Reusable hide-on-scroll logic
mixin AutoHideNavState<T extends StatefulWidget> on State<T> {
  bool navVisible = true;
  bool handleNavScroll(dynamic n) => false;
  void cancelNavTimer() {}
}

class ClipHardEdge extends StatelessWidget {
  const ClipHardEdge({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRect(child: child);
}
