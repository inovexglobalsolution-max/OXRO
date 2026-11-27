import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/home/presentation/widgets/delivery_rating.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';

final _order = CompletedDelivery(
  orderId: 'TEST-1',
  restaurant: 'Spice Route',
  dish: 'Biryani',
  partnerName: 'Arjun V.',
  partnerShortName: 'Arjun',
  partnerRating: '4.9',
  deliveryCountLabel: '1,540',
  elapsedLabel: '22 mins ago',
  deliveryTimeLabel: '22 mins',
  onTime: true,
);

class _Harness extends StatefulWidget {
  const _Harness({required this.saved});

  final List<String> saved;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  Future<void> _save(DeliveryFeedback feedback) async {
    widget.saved.add(feedback.restaurant ? 'restaurant' : 'delivery');
    if (feedback.restaurant) {
      await OrderRatingStore.instance.submitRestaurant(
        orderId: feedback.orderId,
        stars: feedback.stars,
        tags: feedback.compliments,
        note: feedback.note,
        dishStars: const {},
        photoPaths: const [],
      );
    } else {
      await OrderRatingStore.instance.submitPartner(
        orderId: feedback.orderId,
        stars: feedback.stars,
        tags: feedback.compliments,
        note: feedback.note,
      );
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: DeliveryRatingOverlay(
        completedOrder: _order,
        onSubmit: _save,
        child: const SizedBox.expand(),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OrderRatingStore.resetForTests();
  });

  tearDown(() => OrderRatingStore.resetForTests());

  Future<WidgetTester> pumpHarness(
    WidgetTester tester,
    List<String> saved,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_Harness(saved: saved));
    await tester.pumpAndSettle();
    return tester;
  }

  testWidgets('compact card opens a tips-free delivery popup from the bottom', (
    tester,
  ) async {
    final saved = <String>[];
    await pumpHarness(tester, saved);

    expect(find.byKey(const ValueKey('delivery_rating_card')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('delivery_rating_rate_now')),
    );
    await tester.tap(find.byKey(const ValueKey('delivery_rating_rate_now')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('delivery_rating_sheet')), findsOneWidget);
    expect(find.byKey(const ValueKey('delivery_rating_skip')), findsOneWidget);
    expect(find.textContaining('Add Rider Tip'), findsNothing);
    expect(find.textContaining('Subscribe'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('delivery submit continues into the restaurant step', (
    tester,
  ) async {
    final saved = <String>[];
    await pumpHarness(tester, saved);
    await tester.ensureVisible(
      find.byKey(const ValueKey('delivery_rating_rate_now')),
    );
    await tester.tap(find.byKey(const ValueKey('delivery_rating_rate_now')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('delivery_rating_star_5')),
    );
    await tester.tap(find.byKey(const ValueKey('delivery_rating_star_5')));
    await tester.ensureVisible(
      find.byKey(const ValueKey('delivery_rating_submit')),
    );
    await tester.tap(find.byKey(const ValueKey('delivery_rating_submit')));
    await tester.pumpAndSettle();

    expect(saved, ['delivery']);
    expect(
      find.byKey(const ValueKey('restaurant_rating_sheet')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('delivery_rating_sheet')), findsNothing);
    expect(OrderRatingStore.instance.hasPartnerRated('TEST-1'), isTrue);
    expect(OrderRatingStore.instance.hasRestaurantRated('TEST-1'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('skipping delivery goes straight to the restaurant step', (
    tester,
  ) async {
    final saved = <String>[];
    await pumpHarness(tester, saved);
    await tester.ensureVisible(
      find.byKey(const ValueKey('delivery_rating_rate_now')),
    );
    await tester.tap(find.byKey(const ValueKey('delivery_rating_rate_now')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('delivery_rating_skip')),
    );
    await tester.tap(find.byKey(const ValueKey('delivery_rating_skip')));
    await tester.pumpAndSettle();

    expect(saved, isEmpty);
    expect(
      find.byKey(const ValueKey('restaurant_rating_sheet')),
      findsOneWidget,
    );
    expect(OrderRatingStore.instance.hasPartnerRated('TEST-1'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'restaurant submit shows success once and Done closes the sheet',
    (tester) async {
      final saved = <String>[];
      await pumpHarness(tester, saved);
      await tester.ensureVisible(
        find.byKey(const ValueKey('delivery_rating_rate_now')),
      );
      await tester.tap(find.byKey(const ValueKey('delivery_rating_rate_now')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('delivery_rating_skip')),
      );
      await tester.tap(find.byKey(const ValueKey('delivery_rating_skip')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('restaurant_rating_star_5')),
      );
      await tester.tap(find.byKey(const ValueKey('restaurant_rating_star_5')));
      await tester.ensureVisible(
        find.byKey(const ValueKey('restaurant_rating_submit')),
      );
      await tester.tap(find.byKey(const ValueKey('restaurant_rating_submit')));
      await tester.pumpAndSettle();

      expect(saved, ['restaurant']);
      expect(find.byKey(const ValueKey('rating_success')), findsOneWidget);
      expect(OrderRatingStore.instance.hasRestaurantRated('TEST-1'), isTrue);

      await tester.ensureVisible(find.byKey(const ValueKey('rating_done')));
      await tester.tap(find.byKey(const ValueKey('rating_done')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('restaurant_rating_sheet')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('delivery_rating_card')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
