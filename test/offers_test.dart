import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/features/offers/data/offer_store.dart';
import 'package:oxro/features/offers/data/restaurant_offer.dart';
import 'package:oxro/features/offers/presentation/screens/offers_screen.dart';
import 'package:oxro/features/restaurants/presentation/screens/restaurant_screen.dart';

const _offers = [
  RestaurantOffer(
    id: 'off_bbq',
    restaurantId: 'r_bbq',
    restaurantName: 'BBQ Nation',
    title: '50% OFF on family bucket',
    description: 'Weekend special for dine-in and delivery',
    discountLabel: '50% OFF',
    discountPercent: 50,
    terms: 'Valid on orders above Rs.499. One redemption per customer.',
    unread: true,
    validUntil: null,
  ),
  RestaurantOffer(
    id: 'off_thalai',
    restaurantName: 'Thalappakatti Biryani',
    title: 'Free dessert',
    description: 'Complimentary sweet with every biryani',
    discountLabel: 'FREE',
    unread: false,
  ),
];

void main() {
  tearDown(() => OfferStore.instance.resetForTests());

  testWidgets('renders live offer cards and clears the unread badge', (
    tester,
  ) async {
    final store = OfferStore.instance;
    store.setForTests(_offers);

    await tester.pumpWidget(MaterialApp(home: OffersScreen(store: store)));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('offers_screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('offer_card_off_bbq')), findsOneWidget);
    expect(find.byKey(const ValueKey('offer_card_off_thalai')), findsOneWidget);
    expect(find.text('BBQ Nation'), findsOneWidget);
    expect(find.text('50% OFF'), findsOneWidget);
    expect(find.text('Free dessert'), findsOneWidget);
    // Opening the screen marks visible offers seen.
    expect(store.unreadCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expands terms and opens the restaurant from the CTA', (
    tester,
  ) async {
    final store = OfferStore.instance;
    store.setForTests(_offers);

    await tester.pumpWidget(MaterialApp(home: OffersScreen(store: store)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('offer_terms_off_bbq')));
    await tester.pumpAndSettle();
    expect(
      find.text('Valid on orders above Rs.499. One redemption per customer.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('offer_cta_off_bbq')));
    await tester.pumpAndSettle();
    expect(find.byType(RestaurantScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows an honest empty state when no partner has published', (
    tester,
  ) async {
    final store = OfferStore.instance;
    store.setForTests(const []);

    await tester.pumpWidget(MaterialApp(home: OffersScreen(store: store)));
    await tester.pumpAndSettle();

    expect(find.text('No live offers right now'), findsOneWidget);
    expect(find.byKey(const ValueKey('offers_empty_retry')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
