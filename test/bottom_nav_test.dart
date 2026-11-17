import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/home/presentation/screens/home_screen.dart';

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

Future<void> _revealUnder250Tile(WidgetTester tester) async {
  // The cuisine rail scrolls to reveal the fixed tiles on the far right:
  // scroll the page up so the rail clears the bottom nav, then fling the
  // rail itself to reach the Under ₹250 tile.
  await tester.drag(
    find.byKey(const ValueKey('home_scroll')),
    const Offset(0, -400),
  );
  await _settle(tester);
  final rail = find.byKey(const ValueKey('home_quick_cats'));
  for (var i = 0; i < 2; i++) {
    await tester.fling(rail, const Offset(-300, 0), 2000);
    await _settle(tester);
  }
  // One last nudge so the tile sits clear of the right clip edge.
  await tester.drag(rail, const Offset(-120, 0));
  await _settle(tester);
}

void main() {
  testWidgets('Home, raised cart and the 5-item nav form the bar', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    double cx(String key) => tester.getCenter(find.byKey(ValueKey(key))).dx;

    final home = cx('nav_home');
    final favorite = cx('nav_favorite');
    final cart = cx('nav_cart');
    final dining = cx('nav_dining');
    final chat = cx('nav_chat');
    expect(home, lessThan(favorite));
    expect(favorite, lessThan(cart));
    expect(cart, lessThan(dining));
    expect(dining, lessThan(chat));
    expect(
      cart,
      closeTo(tester.getCenter(find.byKey(const ValueKey('nav_bar'))).dx, 1),
    );

    expect(find.byKey(const ValueKey('nav_under250')), findsNothing);
    expect(find.text('Under ₹250'), findsNothing);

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
    final favoriteIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('nav_favorite')),
        matching: find.byIcon(Icons.favorite_rounded),
      ),
    );
    final diningIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('nav_dining')),
        matching: find.byIcon(Icons.restaurant_rounded),
      ),
    );
    final chatIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('nav_chat')),
        matching: find.byIcon(Icons.chat_bubble_rounded),
      ),
    );
    expect(homeIcon.size, 22);
    expect(favoriteIcon.size, 22);
    expect(diningIcon.size, 22);
    expect(chatIcon.size, 22);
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
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _revealUnder250Tile(tester);
    final tile = find.byKey(const ValueKey('home_under250_tile'));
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
}
