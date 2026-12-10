import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/app/repositories/smart_change_repo.dart';
import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';
import 'package:oxro/features/checkout/presentation/screens/payment_method_screen.dart';
import 'package:oxro/features/checkout/presentation/widgets/cod_smart_change_dialog.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/notifications/data/notification_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/wallet/data/wallet_store.dart';

Future<void> _frames(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

final _p320 = Product(
  id: 99320,
  name: 'COD Item 320',
  brand: 'Test Kitchen',
  restaurantId: 'R-TEST',
  restaurantName: 'Test Kitchen',
  imageUrl: 'https://example.com/p.png',
  price: 320,
  mrp: 320,
  rating: 4.5,
  reviews: 10,
  icon: Icons.fastfood_rounded,
  colors: const [Color(0xFFFFF3E0), Color(0xFFFFCC80)],
);
final _p200 = Product(
  id: 99200,
  name: 'COD Item 200',
  brand: 'Test Kitchen',
  restaurantId: 'R-TEST',
  restaurantName: 'Test Kitchen',
  imageUrl: 'https://example.com/p.png',
  price: 200,
  mrp: 200,
  rating: 4.5,
  reviews: 10,
  icon: Icons.fastfood_rounded,
  colors: const [Color(0xFFFFF3E0), Color(0xFFFFCC80)],
);

const _addr = Address(
  id: 'a1',
  label: 'Home',
  name: 'Test User',
  phone: '9876543210',
  line: '123 Main Street',
  city: 'Chennai',
  pin: '600001',
);

void _mockActivate({bool fail = false}) {
  SmartChangeRepo.activateOverride =
      ({
        required int orderAmountPaise,
        required int cashAmountPaise,
        required String customerId,
        required String idempotencyKey,
      }) async {
        if (fail) {
          throw const SmartChangeException('Activation failed');
        }
        return SmartChangeActivation(
          txnId: 'SC-FIX-$orderAmountPaise-$cashAmountPaise',
          orderAmountPaise: orderAmountPaise,
          cashAmountPaise: cashAmountPaise,
          remainingChangePaise: cashAmountPaise - orderAmountPaise,
        );
      };
}

Future<void> _openCodDialog(
  WidgetTester tester, {
  required int orderPaise,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showDialog<CodSmartChangeResult>(
                context: context,
                barrierDismissible: false,
                builder: (_) =>
                    CodSmartChangeDialog(orderAmountPaise: orderPaise),
              ),
              child: const Text('OPEN'),
            ),
          ),
        ),
      ),
    ),
  );
  await _frames(tester, 2);
  await tester.tap(find.text('OPEN'));
  await _frames(tester, 2);
  await tester.tap(find.byKey(const ValueKey('sc_agree')));
  await _frames(tester, 2);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CartStore.resetForTests();
    AddressStore.resetForTests();
    PaymentStore.resetForTests();
    OrderStore.resetForTests();
    WalletStore.resetForTests();
    NotifStore.resetForTests();
    SmartChangeRepo.activateOverride = null;
    SmartChangeRepo.linkOverride = null;
    SmartChangeRepo.creditsOverride = null;
  });

  tearDown(() {
    SmartChangeRepo.activateOverride = null;
    SmartChangeRepo.linkOverride = null;
    SmartChangeRepo.creditsOverride = null;
  });

  testWidgets('EXACT CASH fills amount and enables continue', (tester) async {
    _mockActivate();
    await _openCodDialog(tester, orderPaise: 55139);

    expect(find.byKey(const ValueKey('cod_exact_cash_button')), findsOneWidget);
    expect(find.byKey(const ValueKey('sc_close')), findsOneWidget);
    expect(find.byKey(const ValueKey('sc_back')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('cod_exact_cash_button')));
    await _frames(tester, 2);

    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('cod_cash_input')),
    );
    expect(field.controller?.text, '551.39');
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('sc_continue')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('COD uses server payable amount passed to payment screen', (
    tester,
  ) async {
    _mockActivate();
    CartStore.instance.add(_p320); // local total lower than server payable
    AddressStore.instance.save(_addr);
    await tester.pumpWidget(
      const MaterialApp(home: PaymentMethodScreen(orderAmountPaise: 92600)),
    );
    await _frames(tester, 4);
    await tester.scrollUntilVisible(
      find.text('Cash on Delivery'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await _frames(tester, 2);

    await tester.tap(find.text('Cash on Delivery'));
    await _frames(tester, 3);
    await tester.tap(find.byKey(const ValueKey('sc_agree')));
    await _frames(tester, 2);
    await tester.tap(find.byKey(const ValueKey('cod_exact_cash_button')));
    await _frames(tester, 2);
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('cod_cash_input')),
    );
    expect(field.controller?.text, '926');
  });

  testWidgets('X closes COD popup without selecting COD', (tester) async {
    _mockActivate();
    CodSmartChangeResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showDialog<CodSmartChangeResult>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) =>
                        const CodSmartChangeDialog(orderAmountPaise: 32000),
                  );
                },
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      ),
    );
    await _frames(tester, 2);
    await tester.tap(find.text('OPEN'));
    await _frames(tester, 2);
    await tester.tap(find.byKey(const ValueKey('sc_agree')));
    await _frames(tester, 2);
    await tester.tap(find.byKey(const ValueKey('sc_close')));
    await _frames(tester, 2);

    expect(result, isNotNull);
    expect(result!.confirmed, isFalse);
    expect(PaymentStore.instance.method, isNot(PaymentMethod.cod));
  });

  testWidgets('new cart after completed COD order requires fresh cash popup', (
    tester,
  ) async {
    _mockActivate();
    CartStore.instance.add(_p320);
    AddressStore.instance.save(_addr);

    // Simulate a completed COD order (consent was set, then order reset state).
    PaymentStore.instance.setCodSmartChange(
      txnId: 'SC-OLD',
      cashAmount: 320,
      walletCreditPaise: 0,
      consentAmountPaise: PaymentStore.instance.toPayPaise,
      cartRevision: CartStore.instance.checkoutRevision,
    );
    PaymentStore.instance.select(PaymentMethod.cod, label: 'Cash on Delivery');
    PaymentStore.instance.clearCodSmartChange();
    PaymentStore.instance.select(PaymentMethod.upi);
    CartStore.instance.clear();

    // New order with different amount.
    CartStore.instance.add(_p200);
    await tester.pumpWidget(const MaterialApp(home: PaymentMethodScreen()));
    await _frames(tester, 4);
    await tester.scrollUntilVisible(
      find.text('Cash on Delivery'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await _frames(tester, 2);
    await tester.tap(find.text('Cash on Delivery'));
    await _frames(tester, 3);

    expect(find.byKey(const ValueKey('cod_smart_change')), findsOneWidget);
  });

  test('same address with different name/phone is deduped', () {
    AddressStore.resetForTests();
    final id1 = AddressStore.instance.add(
      const Address(
        id: '',
        label: 'Home',
        name: 'Sachin V',
        phone: '9876543210',
        line: '230 g1 Sri PR Arcade - Itteri Road, Ram Nagar, Meyyanur, Salem',
        city: 'Salem',
        pin: '636004',
      ),
    );
    final id2 = AddressStore.instance.add(
      const Address(
        id: '',
        label: 'Home',
        name: 'S V',
        phone: '+91 98765 43210',
        line: '230 g1 Sri PR Arcade - Itteri Road, Ram Nagar, Meyyanur, Salem',
        city: 'Salem',
        pin: '636004',
      ),
    );
    expect(id1, id2);
    expect(AddressStore.instance.items.length, 1);
  });

  test('editing existing address updates same record', () {
    AddressStore.resetForTests();
    final id = AddressStore.instance.add(_addr);
    AddressStore.instance.update(
      id,
      _addr.copyWith(line: '456 New Street', pin: '600002'),
    );
    expect(AddressStore.instance.items.length, 1);
    expect(AddressStore.instance.items.single.id, id);
    expect(AddressStore.instance.items.single.line, '456 New Street');
  });

  test('stale edit does not create a new address', () {
    AddressStore.resetForTests();
    AddressStore.instance.add(_addr);
    AddressStore.instance.update('missing-id', _addr.copyWith(line: 'Ghost'));
    expect(AddressStore.instance.items.length, 1);
  });
}
