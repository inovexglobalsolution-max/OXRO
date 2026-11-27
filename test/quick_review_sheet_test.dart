import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/screens/orders_screen.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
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

  Future<void> openSheet(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: OrdersScreen(onShopNow: () {})));
    await _settle(tester);
    final star = find.byKey(const ValueKey('rate_star_OXRO123456_4'));
    await tester.ensureVisible(star);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(star);
    await tester.pumpAndSettle();
  }

  testWidgets('card star transfers its rating into the Stitch sheet', (
    tester,
  ) async {
    await openSheet(tester);

    expect(find.byKey(const ValueKey('quick_review_sheet')), findsOneWidget);
    expect(find.textContaining('Rating transferred from card'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('quick_review_food_star_4')),
      findsWidgets,
    );
    expect(
      find.byKey(const ValueKey('quick_review_rider_star_5')),
      findsWidgets,
    );
    expect(find.byKey(const ValueKey('quick_review_tip_30')), findsNothing);
    expect(find.text('Submit Review & Tip'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('food stars update sentiment and compliments toggle', (
    tester,
  ) async {
    await openSheet(tester);

    final star = find.byKey(const ValueKey('quick_review_food_star_5'));
    await tester.ensureVisible(star);
    await tester.tap(star);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Extraordinary! Loved it!'), findsOneWidget);

    final chip = find.byKey(
      const ValueKey('quick_review_compliment_good_portion'),
    );
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('submit saves both ratings and closes the sheet', (tester) async {
    await openSheet(tester);

    final submit = find.byKey(const ValueKey('quick_review_submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await _settle(tester);

    expect(OrderRatingStore.instance.hasPartnerRated('OXRO123456'), isTrue);
    expect(OrderRatingStore.instance.hasRestaurantRated('OXRO123456'), isTrue);
    expect(tester.takeException(), isNull);
  });
}
