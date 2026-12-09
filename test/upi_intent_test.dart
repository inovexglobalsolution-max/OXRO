import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/checkout/data/payment_gateway.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';
import 'package:oxro/features/checkout/data/upi_intent.dart';
import 'package:oxro/features/checkout/data/upi_payment_service.dart';
import 'package:oxro/features/checkout/presentation/screens/checkout_screen.dart';
import 'package:oxro/features/checkout/presentation/screens/payment_method_screen.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/order_store.dart';

const _p = Product(
  id: 901,
  name: 'UPI Tee',
  brand: 'OXRO',
  price: 799,
  mrp: 999,
  rating: 4.2,
  reviews: 100,
  icon: Icons.checkroom,
  colors: [Colors.white, Colors.black],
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

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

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
    SharedPreferences.setMockInitialValues({});
    CartStore.resetForTests();
    AddressStore.resetForTests();
    PaymentStore.resetForTests();
    OrderStore.resetForTests();
    PaymentGateway.instance.resetForTests();
    UpiPaymentService.instance.resetForTests();
  });

  tearDown(() {
    PaymentGateway.instance.resetForTests();
    UpiPaymentService.instance.resetForTests();
  });

  test('buildUpiPayUri formats pa, am, cu, tr, tn', () {
    final uri = buildUpiPayUri(
      merchantVpa: 'oxro@okaxis',
      merchantName: 'OXRO',
      amountPaise: 80600,
      transactionRef: 'oxro_123',
      transactionNote: 'OXRO order payment',
    );
    expect(uri.scheme, 'upi');
    expect(uri.host, 'pay');
    final q = uri.queryParameters;
    expect(q['pa'], 'oxro@okaxis');
    expect(q['pn'], 'OXRO');
    expect(q['am'], '806.00');
    expect(q['cu'], 'INR');
    expect(q['tr'], 'oxro_123');
    expect(q['tn'], 'OXRO order payment');
  });

  test('select() records the UPI app and reset clears it', () {
    PaymentStore.instance.select(
      PaymentMethod.upi,
      label: 'Google Pay',
      upiApp: 'gpay',
    );
    expect(PaymentStore.instance.upiApp, 'gpay');
    expect(PaymentStore.instance.paymentLabel, 'Google Pay');

    PaymentStore.instance.select(PaymentMethod.card, label: 'Credit Card');
    expect(PaymentStore.instance.upiApp, isNull);

    PaymentStore.instance.select(
      PaymentMethod.upi,
      label: 'PhonePe',
      upiApp: 'phonepe',
    );
    PaymentStore.resetForTests();
    expect(PaymentStore.instance.upiApp, isNull);
  });

  testWidgets('Payment screen UPI tiles select direct UPI app', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: PaymentMethodScreen()));
    await _settle(tester);

    await tester.tap(find.text('Google Pay (GPay)').first);
    await _settle(tester);
    expect(PaymentStore.instance.method, PaymentMethod.upi);
    expect(PaymentStore.instance.paymentLabel, 'Google Pay');
    expect(PaymentStore.instance.upiApp, 'gpay');

    await tester.pumpWidget(const MaterialApp(home: PaymentMethodScreen()));
    await _settle(tester);
    await tester.tap(find.text('PhonePe').first);
    await _settle(tester);
    expect(PaymentStore.instance.upiApp, 'phonepe');

    await _dispose(tester);
  });

  testWidgets('Direct UPI launch + verified backend status places order', (
    tester,
  ) async {
    CartStore.instance.add(_p);
    AddressStore.instance.save(_addr);
    PaymentStore.instance.select(
      PaymentMethod.upi,
      label: 'Google Pay',
      upiApp: 'gpay',
    );
    UpiPaymentService.instance.resetForTests();
    UpiPaymentService.instance.debugStatus = 'success';
    await tester.pumpWidget(const MaterialApp(home: CheckoutScreen()));
    await _frames(tester);

    await tester.tap(find.byKey(const ValueKey('checkout_place_order')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(UpiPaymentService.instance.debugLastUpiApp, 'gpay');
    expect(find.byKey(const ValueKey('payment_success_tick')), findsOneWidget);
    expect(CartStore.instance.count, 0);
    expect(tester.takeException(), isNull);
    // Drain the 2s auto-nav timer.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));
    await _dispose(tester);
  });

  testWidgets('Pending/unverified UPI never places order', (tester) async {
    CartStore.instance.add(_p);
    AddressStore.instance.save(_addr);
    PaymentStore.instance.select(
      PaymentMethod.upi,
      label: 'Google Pay',
      upiApp: 'gpay',
    );
    UpiPaymentService.instance.resetForTests();
    UpiPaymentService.instance.debugStatus = 'pending';
    await tester.pumpWidget(const MaterialApp(home: CheckoutScreen()));
    await _frames(tester);

    await tester.tap(find.byKey(const ValueKey('checkout_place_order')));
    await _frames(tester, 8);

    expect(find.byKey(const ValueKey('payment_success_tick')), findsNothing);
    expect(CartStore.instance.count, 1);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });
}
