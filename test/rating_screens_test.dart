import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/data/tip_payment.dart';
import 'package:oxro/features/orders/presentation/screens/orders_screen.dart';
import 'package:oxro/features/orders/presentation/screens/rate_delivery_partner_screen.dart';
import 'package:oxro/features/orders/presentation/screens/rate_restaurant_screen.dart';
import 'package:oxro/features/orders/presentation/screens/tracking_screen.dart';
import 'package:oxro/app/repositories/order_repo.dart';

const _dish = Product(
  id: 77001,
  name: 'Paneer Bowl',
  brand: 'Green Bowl',
  restaurantId: 'r_paradise',
  restaurantName: 'Paradise Biryani',
  price: 249,
  mrp: 299,
  rating: 4.3,
  reviews: 120,
  icon: Icons.rice_bowl,
  colors: [Colors.white, Colors.green],
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _tapKey(WidgetTester tester, String key, String scrollKey) async {
  final finder = find.byKey(ValueKey(key));
  await tester.dragUntilVisible(
    finder,
    find.byKey(ValueKey(scrollKey)),
    const Offset(0, -320),
  );
  await tester.pump();
  final center = tester.getCenter(finder);
  if (center.dy < 360) {
    await tester.drag(
      find.byKey(ValueKey(scrollKey)),
      Offset(0, 380 - center.dy),
    );
    await tester.pump();
  }
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OrderStore.resetForTests();
    CartStore.resetForTests();
    OrderRatingStore.resetForTests();
    TipPaymentFlow.resetForTests();
    RateRestaurantScreen.debugPickPhotos = null;
    TrackingScreen.debugTrackingOverride = null;
    TrackingScreen.debugForceDeliveredStatus = false;
  });

  tearDown(() {
    RateRestaurantScreen.debugPickPhotos = null;
    TrackingScreen.debugTrackingOverride = null;
    TrackingScreen.debugForceDeliveredStatus = false;
    TipPaymentFlow.resetForTests();
    OrderRatingStore.resetForTests();
  });

  test(
    'store merges partner + restaurant halves and adjusts averages',
    () async {
      await OrderRatingStore.instance.submitPartner(
        orderId: 'R1',
        stars: 4,
        tags: const ['Polite & friendly'],
        note: '',
        partnerId: 'DP1',
        partnerName: 'Rathan',
      );
      final merged = await OrderRatingStore.instance.submitRestaurant(
        orderId: 'R1',
        stars: 5,
        tags: const ['Tasty food'],
        note: 'Loved it',
        restaurantId: 'r_paradise',
        restaurantName: 'Paradise Biryani',
        dishStars: const {77001: 4},
        photoPaths: const ['memory://photo_0'],
      );

      expect(merged.partnerStars, 4);
      expect(merged.restaurantStars, 5);
      expect(merged.dishStars[77001], 4);
      expect(OrderRatingStore.instance.hasPartnerRated('R1'), isTrue);
      expect(OrderRatingStore.instance.hasRestaurantRated('R1'), isTrue);
      expect(
        OrderRatingStore.instance.adjustedRestaurantRating(
          restaurantId: 'r_paradise',
          base: 4.5,
          baseCount: 10,
        ),
        closeTo(4.5, 0.05),
      );
      expect(
        OrderRatingStore.instance.adjustedPartnerRating(
          partnerId: 'DP1',
          base: 4.8,
          baseCount: 2,
        ),
        closeTo(4.5, 0.05),
      );
      expect(
        OrderRatingStore.instance.adjustedPartnerRating(
          partnerId: 'OTHER',
          base: 4.8,
          baseCount: 2,
        ),
        4.8,
      );
    },
  );

  testWidgets('partner screen rates, pays tip and submits', (tester) async {
    TipPaymentFlow.debugForceUpiSuccess = true;
    TipPaymentFlow.debugSkipRouteSheet = true;
    await tester.pumpWidget(
      const MaterialApp(
        home: RateDeliveryPartnerScreen(
          orderId: 'RATE-1',
          partnerId: 'DP1',
          partnerName: 'Rathan Kumar',
        ),
      ),
    );
    await _settle(tester);

    expect(find.byKey(const ValueKey('rate_partner_screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('rate_partner_name')), findsOneWidget);

    const scroll = 'rate_partner_scroll';
    await _tapKey(tester, 'rate_partner_star_3', scroll);
    await _tapKey(tester, 'rate_partner_tag_polite_courteous', scroll);
    await _tapKey(tester, 'rate_tip_30', scroll);
    await _tapKey(tester, 'rate_tip_pay', scroll);
    await _settle(tester);
    expect(find.byKey(const ValueKey('rate_tip_paid')), findsOneWidget);
    expect(TipPaymentFlow.debugLastUpiUri.toString(), contains('am=30.00'));

    await tester.enterText(
      find.byKey(const ValueKey('rate_partner_note')),
      'On time and polite',
    );
    await tester.tap(find.byKey(const ValueKey('rate_partner_submit')));
    await _settle(tester);

    final saved = OrderRatingStore.instance.forOrder('RATE-1');
    expect(saved, isNotNull);
    expect(saved!.partnerStars, 3);
    expect(saved.partnerTags, contains('Polite & Courteous 😊'));
    expect(saved.partnerNote, 'On time and polite');
    expect(saved.tipPaise, 3000);
    expect(saved.tipStatus, 'pending_verification');
    expect(tester.takeException(), isNull);
  });

  testWidgets('restaurant screen rates dishes, attaches photo and submits', (
    tester,
  ) async {
    RateRestaurantScreen.debugPickPhotos = () async => [
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
      ),
    ];
    await tester.pumpWidget(
      const MaterialApp(
        home: RateRestaurantScreen(
          orderId: 'RATE-2',
          restaurantId: 'r_paradise',
          restaurantName: 'Paradise Biryani',
          products: [_dish],
        ),
      ),
    );
    await _settle(tester);

    expect(
      find.byKey(const ValueKey('rate_restaurant_screen')),
      findsOneWidget,
    );
    const scroll = 'rate_restaurant_scroll';
    await _tapKey(tester, 'rate_restaurant_star_4', scroll);
    await _tapKey(tester, 'rate_dish_like_77001', scroll);
    await _tapKey(tester, 'rate_dish_upload', scroll);
    await _settle(tester);
    expect(find.byKey(const ValueKey('rate_photo_0')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('rate_restaurant_note')),
      'Great biryani',
    );
    await tester.tap(find.byKey(const ValueKey('rate_restaurant_submit')));
    await _settle(tester);

    final saved = OrderRatingStore.instance.forOrder('RATE-2');
    expect(saved, isNotNull);
    expect(saved!.restaurantStars, 4);
    expect(saved.restaurantTags, contains('Taste & Flavors 🍛'));
    expect(saved.dishStars[77001], 5);
    expect(saved.photoPaths, hasLength(1));
    expect(saved.restaurantNote, 'Great biryani');
    expect(tester.takeException(), isNull);
  });

  testWidgets('restaurant screen fits 320 and 390 without overflow', (
    tester,
  ) async {
    for (final size in [const Size(320, 568), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: RateRestaurantScreen(
            orderId: 'RATE-OVERFLOW',
            restaurantId: 'r_paradise',
            restaurantName: 'Paradise Biryani',
            products: const [_dish],
          ),
        ),
      );
      await _settle(tester);
      await tester.drag(
        find.byKey(const ValueKey('rate_restaurant_scroll')),
        const Offset(0, -900),
      );
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: 'at $size');
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    }
  });

  testWidgets('low restaurant rating requires a reason', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RateRestaurantScreen(
          orderId: 'RATE-3',
          restaurantId: 'r_paradise',
          restaurantName: 'Paradise Biryani',
        ),
      ),
    );
    await _settle(tester);
    await _tapKey(tester, 'rate_restaurant_star_2', 'rate_restaurant_scroll');
    await tester.tap(find.byKey(const ValueKey('rate_restaurant_submit')));
    await _settle(tester);
    expect(find.text('A valid reason must be entered'), findsOneWidget);
    expect(OrderRatingStore.instance.forOrder('RATE-3'), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('delivered order cards show both rating entries', (tester) async {
    await tester.pumpWidget(MaterialApp(home: OrdersScreen(onShopNow: () {})));
    await _settle(tester);

    expect(
      find.byKey(const ValueKey('rate_partner_OXRO123456')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('rate_restaurant_OXRO123456')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('rate_partner_OXRO123457')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('rate_partner_OXRO123456')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rate_partner_screen')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('QA flag shows rating banner on shipped order tracking', (
    tester,
  ) async {
    TrackingScreen.debugForceDeliveredStatus = true;
    await tester.pumpWidget(
      const MaterialApp(home: TrackingScreen(orderId: 'OXRO123457')),
    );
    await _settle(tester);

    expect(find.byKey(const ValueKey('track_rate_banner')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('track_rate_banner_partner')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('track_rate_banner_restaurant')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('track_rate_banner_partner')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rate_partner_screen')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tracking delivered exposes partner and restaurant entries', (
    tester,
  ) async {
    TrackingScreen.debugTrackingOverride = const LiveTracking(
      status: 'delivered',
      estimatedArrivalMinutes: 0,
      partnerName: 'Rathan Kumar',
      partnerId: 'DP1',
      partnerRating: 4.8,
      partnerCompletedDeliveries: 12,
    );
    await tester.pumpWidget(
      const MaterialApp(home: TrackingScreen(orderId: 'OXRO123456')),
    );
    await _settle(tester);

    expect(find.byKey(const ValueKey('track_rate_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('track_rate_restaurant')), findsOneWidget);
    await _tapKey(tester, 'track_rate_btn', 'track_screen');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rate_partner_screen')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
