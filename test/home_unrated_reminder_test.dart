import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/home/presentation/widgets/unrated_order_reminder.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';

const _food = Product(
  id: 88002,
  name: 'Royal Dum Biryani',
  brand: 'Copper Chimney',
  restaurantId: 'R-CC',
  restaurantName: 'Copper Chimney & Biryani Co.',
  price: 329,
  mrp: 399,
  rating: 4.6,
  reviews: 200,
  icon: Icons.rice_bowl,
  colors: [Colors.white, Colors.orange],
);

MockOrder _delivered({
  String id = 'UNRATED-1',
  OrderStatus status = OrderStatus.delivered,
}) => MockOrder(
  id: id,
  date: 'Yesterday',
  status: status,
  products: const [_food],
  restaurantId: 'R-CC',
  restaurantName: 'Copper Chimney & Biryani Co.',
  deliveredAt: DateTime.now().subtract(const Duration(hours: 10)),
);

Future<void> _rateAllRecent() async {
  final now = DateTime.now();
  for (final o in OrderStore.instance.past) {
    final at = o.deliveredAt;
    if (o.status == OrderStatus.delivered &&
        at != null &&
        !at.isAfter(now) &&
        now.difference(at) <= const Duration(hours: 48)) {
      await OrderRatingStore.instance.submitRestaurant(
        orderId: o.id,
        stars: 5,
        tags: const [],
        note: '',
        dishStars: const {},
        photoPaths: const [],
      );
      await OrderRatingStore.instance.submitPartner(
        orderId: o.id,
        stars: 5,
        tags: const [],
        note: '',
        partnerName: 'Rajesh',
      );
    }
  }
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: UnratedOrderReminder()));
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OrderStore.resetForTests();
    OrderRatingStore.resetForTests();
  });

  tearDown(() {
    OrderStore.resetForTests();
    OrderRatingStore.resetForTests();
  });

  testWidgets('shows pending review card and dismiss hides it', (tester) async {
    OrderStore.instance.injectForTests(_delivered());
    await _pump(tester);

    expect(find.byKey(const ValueKey('home_unrated_reminder')), findsOneWidget);
    expect(find.textContaining('Pending Review'), findsOneWidget);
    expect(find.text('Royal Dum Biryani'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('home_unrated_dismiss')));
    await tester.pump();
    expect(find.byKey(const ValueKey('home_unrated_reminder')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('star tap updates the quick rating', (tester) async {
    OrderStore.instance.injectForTests(_delivered());
    await _pump(tester);

    expect(find.byIcon(Icons.star_rounded), findsNWidgets(4));
    await tester.tap(find.byKey(const ValueKey('home_unrated_star_5')));
    await tester.pump();
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Rate Now opens the delivery rating screen', (tester) async {
    OrderStore.instance.injectForTests(_delivered());
    await _pump(tester);

    await tester.tap(find.byKey(const ValueKey('home_unrated_rate_now')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rate_partner_screen')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rated and cancelled orders show no reminder', (tester) async {
    await _rateAllRecent();
    await _pump(tester);
    expect(find.byKey(const ValueKey('home_unrated_reminder')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    OrderRatingStore.resetForTests();
    await _rateAllRecent();
    OrderStore.instance.injectForTests(
      _delivered(id: 'CANCELLED-1', status: OrderStatus.cancelled),
    );
    await _pump(tester);
    expect(find.byKey(const ValueKey('home_unrated_reminder')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no overflow at 320 and 390', (tester) async {
    for (final size in [const Size(320, 568), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      OrderStore.resetForTests();
      OrderStore.instance.injectForTests(_delivered(id: 'UNRATED-$size'));
      await _pump(tester);
      expect(tester.takeException(), isNull, reason: 'at $size');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
