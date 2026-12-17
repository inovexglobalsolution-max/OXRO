import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/home/presentation/screens/home_screen.dart';
import 'package:oxro/features/home/presentation/widgets/food_home_tab.dart';
import 'package:oxro/features/offers/data/offer_store.dart';
import 'package:oxro/features/offers/data/restaurant_offer.dart';

const _tee = Product(
  id: 9101,
  name: 'Nav Tee',
  brand: 'OXRO',
  price: 499,
  mrp: 699,
  rating: 4.5,
  reviews: 120,
  icon: Icons.checkroom,
  colors: [Colors.white, Colors.black],
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(Container());
}

void main() {
  setUp(CartStore.resetForTests);
  tearDown(() {
    CartStore.resetForTests();
    OfferStore.instance.resetForTests();
  });

  testWidgets('Food, Dining, Orders, Offers and OXRO AI form the dock', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    double cx(String key) => tester.getCenter(find.byKey(ValueKey(key))).dx;

    final food = cx('nav_food');
    final dining = cx('nav_dining');
    final orders = cx('nav_orders');
    final offers = cx('nav_offers');
    final ai = cx('nav_ai');
    expect(food, lessThan(dining));
    expect(dining, lessThan(orders));
    expect(orders, lessThan(offers));
    expect(offers, lessThan(ai));

    final nav = find.byKey(const ValueKey('oxro_bottom_nav'));
    expect(nav, findsOneWidget);
    expect(find.byKey(const ValueKey('nav_home')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav_favorite')), findsNothing);
    expect(find.byKey(const ValueKey('nav_chat')), findsNothing);
    for (final label in ['Food', 'Dining', 'Orders', 'Offers', 'OXRO AI']) {
      expect(
        find.descendant(of: nav, matching: find.text(label)),
        findsOneWidget,
      );
    }

    final bar = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('nav_bar')),
    );
    final decoration = bar.decoration as BoxDecoration;
    expect(decoration.color, Colors.white);
    expect(decoration.borderRadius, BorderRadius.circular(24));

    CartStore.instance.add(_tee);
    await _settle(tester);
    expect(find.byKey(const ValueKey('nav_cart')), findsOneWidget);
    expect(find.byKey(const ValueKey('bag_badge_count')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav_cart')));
    await _settle(tester);
    expect(find.text('My Cart'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('OXRO AI nav opens the AI chat screen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('nav_ai')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('ai_chat_screen')), findsOneWidget);
    expect(find.text('OXRO AI'), findsWidgets);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Orders nav opens the live orders screen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('nav_orders')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('orders_list')), findsWidgets);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Offers nav opens the live offers screen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('nav_offers')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('offers_screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('offers_unread_pill')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Dining nav opens the dineout screen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('nav_dining')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('dineout_screen')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Under ₹250 category tile opens the budget listing', (
    tester,
  ) async {
    OfferSelectorTestHook.frozenFace = false;
    addTearDown(() => OfferSelectorTestHook.frozenFace = null);
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('home_offer_selector')),
      find.byKey(const ValueKey('home_scroll')),
      const Offset(0, -200),
    );
    await _settle(tester);
    final tile = find.byKey(const ValueKey('home_offer_selector'));
    expect(tile, findsOneWidget);

    await tester.tap(tile);
    await _settle(tester);
    expect(find.byKey(const ValueKey('restaurant_list')), findsOneWidget);
    expect(find.text('Under ₹250'), findsWidgets);
    expect(
      find.byKey(const ValueKey('restaurant_filter_budget')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Raised cart keeps the bag badge', (tester) async {
    CartStore.instance.add(_tee);
    addTearDown(CartStore.resetForTests);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    expect(find.byKey(const ValueKey('nav_cart')), findsOneWidget);
    expect(find.byKey(const ValueKey('bag_badge_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('bag_badge_count')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Cart bar fits with a large bottom system inset', (tester) async {
    // 3-button-nav devices report ~42dp bottom padding. The hideable
    // nav must include that inset in its OverflowBox cap, otherwise
    // minHeight (124+42=166) exceeds maxHeight (150) and layout breaks
    // (18px bottom overflow on device).
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 600);
    tester.view.viewPadding = const FakeViewPadding(bottom: 42);
    tester.view.padding = const FakeViewPadding(bottom: 42);
    addTearDown(() {
      tester.view.resetDevicePixelRatio();
      tester.view.resetPhysicalSize();
      tester.view.resetViewPadding();
      tester.view.resetPadding();
    });
    CartStore.instance.add(_tee);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    expect(find.byKey(const ValueKey('nav_cart')), findsOneWidget);
    expect(find.byKey(const ValueKey('oxro_bottom_nav')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Offers nav shows the unread dot from the offer store', (
    tester,
  ) async {
    OfferStore.instance.setForTests(const [
      RestaurantOffer(
        id: 'off_1',
        restaurantName: 'BBQ Inn',
        title: '50% OFF',
        unread: true,
      ),
      RestaurantOffer(
        id: 'off_2',
        restaurantName: 'Thalappakatti Biryani',
        title: 'Free dessert',
        unread: false,
      ),
    ]);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    expect(find.byKey(const ValueKey('nav_offers_badge')), findsOneWidget);
    await _dispose(tester);
  });
}
