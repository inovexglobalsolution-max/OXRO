import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/home/presentation/screens/home_screen.dart';
import 'package:oxro/features/orders/data/order_store.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
}

const _food = Product(
  id: 88001,
  name: 'Paneer Bowl',
  brand: 'Green Bowl',
  restaurantId: 'R-FOOD',
  restaurantName: 'Green Bowl',
  price: 249,
  mrp: 299,
  rating: 4.3,
  reviews: 120,
  icon: Icons.rice_bowl,
  colors: [Colors.white, Colors.green],
);

void main() {
  setUp(OrderStore.resetForTests);
  tearDown(OrderStore.resetForTests);

  testWidgets('Active order shows resume banner and opens tracking', (
    tester,
  ) async {
    // resetForTests reseeds two in-flight demo orders.
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen(welcomeName: 'Priya')),
    );
    await _settle(tester);

    OrderStore.instance.injectForTests(
      const MockOrder(
        id: 'ACTIVE1',
        date: 'Today',
        status: OrderStatus.outForDelivery,
        products: [_food],
        restaurantId: 'R-FOOD',
        restaurantName: 'Green Bowl',
      ),
    );
    await _settle(tester);

    expect(
      find.byKey(const ValueKey('home_active_order_banner')),
      findsOneWidget,
    );
    expect(find.text('Order on the way · +2 more'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('home_active_order_banner')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('track_eta_pill')), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('Terminal orders do not count as active', (tester) async {
    OrderStore.instance.injectForTests(
      const MockOrder(
        id: 'CAN1',
        date: 'Today',
        status: OrderStatus.cancelled,
        products: [_food],
        restaurantId: 'R-FOOD',
        restaurantName: 'Green Bowl',
      ),
    );
    expect(OrderStore.instance.active.where((o) => o.id == 'CAN1'), isEmpty);
  });
}
