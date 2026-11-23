import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/home/presentation/screens/home_screen.dart';

const _p1 = Product(
  id: 2001,
  name: 'Narrow Jacket',
  brand: 'Nike',
  price: 6099,
  mrp: 7999,
  rating: 4.6,
  reviews: 500,
  icon: Icons.checkroom,
  colors: [Color(0xFFFFE3CB), Color(0xFFFFC79B)],
);
const _p2 = Product(
  id: 2002,
  name: 'Narrow Shoes',
  brand: 'Puma',
  price: 6099,
  mrp: 7999,
  rating: 4.4,
  reviews: 300,
  icon: Icons.directions_run,
  colors: [Color(0xFFD8EBFF), Color(0xFFA9CDFB)],
);
const _p3 = Product(
  id: 2003,
  name: 'Narrow Tee',
  brand: 'OXRO',
  price: 6099,
  mrp: 7999,
  rating: 4.2,
  reviews: 100,
  icon: Icons.checkroom,
  colors: [Colors.white, Colors.black],
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  testWidgets('Home shows no floating cart bar; nav badge carries the count', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    CartStore.resetForTests();
    CartStore.instance.add(_p1);
    CartStore.instance.add(_p2);
    CartStore.instance.add(_p3);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    expect(find.byKey(const ValueKey('cart_bar')), findsNothing);
    expect(find.text('VIEW CART'), findsNothing);
    expect(
      tester
          .widgetList(find.byKey(const ValueKey('bag_badge_count')))
          .map((w) => (w as Text).data)
          .toSet(),
      {'3'},
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('nav_cart')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('cart_bar')), findsNothing);
    expect(tester.takeException(), isNull);

    CartStore.resetForTests();
    await tester.pumpWidget(Container());
  });
}
