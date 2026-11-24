import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/app/router/route_observer.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/home/presentation/screens/home_screen.dart';

const _resetProduct = Product(
  id: 88001,
  name: 'Reset Tee',
  brand: 'OXRO',
  price: 199,
  mrp: 299,
  rating: 4.2,
  reviews: 10,
  icon: Icons.checkroom_outlined,
  colors: [Colors.white, Colors.blue],
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

double _homeOffset(WidgetTester tester) => tester
    .widget<CustomScrollView>(find.byKey(const ValueKey('home_scroll')))
    .controller!
    .offset;

Future<void> _scrollHomeDown(WidgetTester tester) async {
  await tester.drag(
    find.byKey(const ValueKey('home_scroll')),
    const Offset(0, -600),
  );
  await _settle(tester);
}

void main() {
  setUp(CartStore.resetForTests);
  tearDown(CartStore.resetForTests);

  testWidgets('Home resets to top after Home -> Bag tab -> Home', (
    tester,
  ) async {
    CartStore.instance.add(_resetProduct);
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    expect(_homeOffset(tester), 0);
    await _scrollHomeDown(tester);
    expect(_homeOffset(tester), greaterThan(100));

    await tester.tap(find.byKey(const ValueKey('nav_cart')));
    await _settle(tester);
    expect(find.text('My Cart'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav_home')));
    await _settle(tester);
    expect(_homeOffset(tester), 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(Container());
  });

  testWidgets('Home resets to top after Home -> Dineout -> back -> Home', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [routeObserver],
        home: const HomeScreen(),
      ),
    );
    await _settle(tester);

    expect(_homeOffset(tester), 0);
    await _scrollHomeDown(tester);
    expect(_homeOffset(tester), greaterThan(100));

    await tester.tap(find.byKey(const ValueKey('nav_dining')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('dineout_screen')), findsOneWidget);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pop();
    await _settle(tester);
    expect(find.byKey(const ValueKey('dineout_screen')), findsNothing);
    expect(_homeOffset(tester), 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(Container());
  });

  testWidgets('Home reset is repeatable across multiple round trips', (
    tester,
  ) async {
    CartStore.instance.add(_resetProduct);
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await _settle(tester);

    for (var round = 0; round < 3; round++) {
      await _scrollHomeDown(tester);
      expect(_homeOffset(tester), greaterThan(100));
      await tester.tap(find.byKey(const ValueKey('nav_cart')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('nav_home')));
      await _settle(tester);
      expect(_homeOffset(tester), 0);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(Container());
  });
}
