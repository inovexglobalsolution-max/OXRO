import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/app/repositories/order_repo.dart';
import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';
import 'package:oxro/features/checkout/presentation/screens/checkout_screen.dart';
import 'package:oxro/features/orders/data/bill_summary.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/home/data/home_data.dart';

const _p = Product(
  id: 931,
  name: 'Foundation Bowl',
  brand: 'OXRO',
  restaurantId: 'R-FOUNDATION',
  restaurantName: 'Foundation Kitchen',
  price: 799,
  mrp: 999,
  rating: 4.3,
  reviews: 88,
  icon: Icons.rice_bowl,
  colors: [Colors.white],
);

const _addr = Address(
  id: 'home1',
  label: 'Home',
  name: 'Sachin V',
  phone: '9876543210',
  line: '123, Anna Nagar',
  city: 'Chennai',
  pin: '600040',
);

Future<void> _frames(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(Container());
}

void main() {
  setUp(() {
    CartStore.resetForTests();
    AddressStore.resetForTests();
    PaymentStore.resetForTests();
    OrderStore.resetForTests();
    OrderRepo.debugQuoteOverride = const BillSummary(
      itemTotalPaise: 28000,
      foodGstPaise: 1400,
      deliveryPartnerFeePaise: 3300,
      deliveryGstPaise: 165,
      platformFeePaise: 1439,
      platformGstPaise: 270,
      payOnDeliveryFeePaise: 300,
      payOnDeliveryGstPaise: 72,
      totalGstPaise: 1907,
      otherChargesPaise: 5039,
      grandTotalPaise: 34946,
      cashRoundOffPaise: 54,
      finalAmountPayablePaise: 35000,
      paymentMethod: 'upi',
    );
  });

  tearDown(() => OrderRepo.debugQuoteOverride = null);

  Future<void> pumpCheckout(WidgetTester tester) async {
    CartStore.instance.add(_p);
    AddressStore.instance.save(_addr);
    await tester.pumpWidget(const MaterialApp(home: CheckoutScreen()));
    await _frames(tester);
  }

  testWidgets('Foundation card renders as final section, nothing selected', (
    tester,
  ) async {
    await pumpCheckout(tester);

    final card = find.byKey(const ValueKey('foundation_card'));
    await tester.ensureVisible(card);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey('foundation_card')), findsOneWidget);
    expect(find.text('OXRO'), findsOneWidget);
    expect(find.text('Foundation'), findsOneWidget);
    expect(find.text('100+'), findsOneWidget);
    expect(find.text('500+'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Your Support Feeds Hope'), findsOneWidget);
    expect(PaymentStore.instance.donationPaise, 0);
    expect(
      PaymentStore.instance.toPayPaise,
      PaymentStore.instance.quote.grandTotalPaise,
    );
    expect(find.text('OXRO Foundation donation'), findsNothing);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Picking ₹30 selects it, bill shows the donation row + total', (
    tester,
  ) async {
    await pumpCheckout(tester);
    final before = PaymentStore.instance.toPayPaise;

    final chip = find.byKey(const ValueKey('foundation_amount_30'));
    await tester.ensureVisible(chip);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(chip);
    await _frames(tester, 2);

    expect(PaymentStore.instance.donationPaise, 3000);
    expect(PaymentStore.instance.toPayPaise, before + 3000);

    expect(find.text('OXRO Foundation donation'), findsOneWidget);

    // Delivery partner tip and donation are separate lines/totals.
    expect(PaymentStore.instance.quote.tipPaise, 0);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Tapping a selected preset clears the donation', (tester) async {
    await pumpCheckout(tester);

    final chip = find.byKey(const ValueKey('foundation_amount_50'));
    await tester.ensureVisible(chip);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(chip);
    await _frames(tester, 2);
    expect(PaymentStore.instance.donationPaise, 5000);

    await tester.tap(chip);
    await _frames(tester, 2);
    expect(PaymentStore.instance.donationPaise, 0);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Custom dialog validates and applies ₹75', (tester) async {
    await pumpCheckout(tester);

    final custom = find.byKey(const ValueKey('foundation_custom'));
    await tester.ensureVisible(custom);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(custom);
    await _frames(tester, 2);

    expect(
      find.byKey(const ValueKey('foundation_custom_dialog')),
      findsOneWidget,
    );

    // Zero is rejected; dialog stays open with an inline error.
    await tester.enterText(
      find.byKey(const ValueKey('foundation_custom_field')),
      '0',
    );
    await tester.tap(find.byKey(const ValueKey('foundation_custom_apply')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Enter an amount between ₹1 and ₹2000'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('foundation_custom_dialog')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('foundation_custom_field')),
      '75',
    );
    await tester.tap(find.byKey(const ValueKey('foundation_custom_apply')));
    await _frames(tester, 2);

    expect(PaymentStore.instance.donationPaise, 7500);
    expect(find.text('₹75'), findsWidgets);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Foundation card has no overflow at 320 width', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await pumpCheckout(tester);

    final card = find.byKey(const ValueKey('foundation_card'));
    await tester.ensureVisible(card);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('foundation_card')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });
}
