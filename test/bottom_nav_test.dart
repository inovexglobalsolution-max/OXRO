import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/app/theme/app_colors.dart';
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
  tearDown(() => OfferStore.instance.resetForTests());

  testWidgets('Home, OXRO AI, raised cart, Dining and Offers form the bar', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    double cx(String key) => tester.getCenter(find.byKey(ValueKey(key))).dx;

    final home = cx('nav_home');
    final ai = cx('nav_ai');
    final cart = cx('nav_cart');
    final dining = cx('nav_dining');
    final offers = cx('nav_offers');
    expect(home, lessThan(ai));
    expect(ai, lessThan(cart));
    expect(cart, lessThan(dining));
    expect(dining, lessThan(offers));
    expect(
      cart,
      closeTo(tester.getCenter(find.byKey(const ValueKey('nav_bar'))).dx, 1),
    );

    expect(find.byKey(const ValueKey('nav_favorite')), findsNothing);
    expect(find.byKey(const ValueKey('nav_chat')), findsNothing);

    final bar = tester.widget<Container>(find.byKey(const ValueKey('nav_bar')));
    final decoration = bar.decoration! as BoxDecoration;
    expect(decoration.color, OxroColors.authBlue);
    expect(decoration.gradient, isNull);

    final barTop = tester.getTopLeft(find.byKey(const ValueKey('nav_bar'))).dy;
    final cartTop = tester
        .getTopLeft(find.byKey(const ValueKey('nav_cart_button')))
        .dy;
    expect(
      cartTop,
      lessThan(barTop - 8),
      reason: 'cart button should lift above the bar',
    );

    final homeIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('nav_home')),
        matching: find.byIcon(Icons.home_rounded),
      ),
    );
    final aiIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('nav_ai')),
        matching: find.byIcon(Icons.auto_awesome_rounded),
      ),
    );
    final diningIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('nav_dining')),
        matching: find.byIcon(Icons.restaurant_rounded),
      ),
    );
    final offersIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('nav_offers')),
        matching: find.byIcon(Icons.local_offer_rounded),
      ),
    );
    expect(homeIcon.size, 24);
    expect(aiIcon.size, 24);
    expect(diningIcon.size, 24);
    expect(offersIcon.size, 24);
    expect(
      tester.getSize(find.byKey(const ValueKey('nav_cart_button'))).width,
      58,
    );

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
    // Pin the offers selector on the UNDER ₹250 face (no 2s timer in tests).
    OfferSelectorTestHook.frozenFace = false;
    addTearDown(() => OfferSelectorTestHook.frozenFace = null);
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);
    // Rail sits below the fold at 800×600 — scroll it into view first.
    await tester.drag(
      find.byKey(const ValueKey('home_scroll')),
      const Offset(0, -400),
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
    CartStore.resetForTests();
    CartStore.instance.add(_tee);
    addTearDown(CartStore.resetForTests);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    expect(find.byKey(const ValueKey('nav_cart_button')), findsOneWidget);
    expect(find.byKey(const ValueKey('bag_badge_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('bag_badge_count')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Offers nav shows the unread badge from the offer store', (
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
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nav_offers_badge')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    await _dispose(tester);
  });
}
