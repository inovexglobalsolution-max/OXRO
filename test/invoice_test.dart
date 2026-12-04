import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/orders/data/bill_summary.dart';
import 'package:oxro/features/orders/data/invoice_pdf_service.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/screens/invoice_screen.dart';
import 'package:oxro/features/orders/presentation/screens/order_details_screen.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _dispose(WidgetTester t) async => t.pumpWidget(Container());

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    OrderStore.resetForTests();
  });
  tearDown(OrderStore.resetForTests);

  testWidgets('Invoice A vs B shows selected order data', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: OrderDetailsScreen(orderId: 'OXRO123457')),
    );
    await _settle(tester);
    expect(find.text('3457'), findsOneWidget);
    await _dispose(tester);

    await tester.pumpWidget(
      const MaterialApp(home: OrderDetailsScreen(orderId: 'OXRO123456')),
    );
    await _settle(tester);
    expect(find.text('3456'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('InvoiceScreen download & share do not crash', (tester) async {
    InvoicePdfService.debugForceFailure = true;
    await tester.pumpWidget(
      const MaterialApp(home: InvoiceScreen(orderId: 'OXRO123457')),
    );
    await _settle(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await _settle(tester);
    final dl = find.byKey(const ValueKey('invoice_download'));
    await tester.tap(dl);
    await _settle(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await _settle(tester);
    final sh = find.byKey(const ValueKey('invoice_share'));
    await tester.tap(sh);
    await _settle(tester);
    expect(tester.takeException(), isNull);
    InvoicePdfService.debugForceFailure = false;
    await _dispose(tester);
  });

  testWidgets('Bill Summary shows backend-calculated values only', (
    tester,
  ) async {
    final seeded = OrderStore.instance.all.first;
    OrderStore.instance.placeOrder(
      id: 'BILL_REF',
      products: seeded.products,
      paymentMethod: 'cod',
      billSummary: const BillSummary(
        itemTotalPaise: 28000,
        foodGstPaise: 1400,
        deliveryPartnerFeePaise: 2400,
        deliveryGstPaise: 120,
        platformFeePaise: 1439,
        platformGstPaise: 270,
        payOnDeliveryFeePaise: 300,
        payOnDeliveryGstPaise: 72,
        totalGstPaise: 1862,
        otherChargesPaise: 4299,
        grandTotalPaise: 34161,
        cashRoundOffPaise: 39,
        finalAmountPayablePaise: 34200,
        paymentMethod: 'cod',
      ),
    );

    await tester.pumpWidget(
      const MaterialApp(home: InvoiceScreen(orderId: 'BILL_REF')),
    );
    await _settle(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await _settle(tester);

    expect(find.text('₹280.00'), findsWidgets);
    expect(find.text('₹18.62'), findsOneWidget);
    expect(find.text('₹24.00'), findsWidgets);
    expect(find.text('₹14.39'), findsOneWidget);
    expect(find.text('₹3.00'), findsOneWidget);
    expect(find.text('₹41.39'), findsNothing);
    expect(find.text('₹341.61'), findsOneWidget);
    expect(find.text('₹0.39'), findsOneWidget);
    expect(find.text('₹342.00'), findsOneWidget);
    expect(find.text('Pay on delivery fee'), findsOneWidget);
    expect(find.text('Restaurant packaging'), findsNothing);
    expect(find.text('GST Calculation'), findsNothing);
    expect(find.byKey(const ValueKey('invoice_final_amount')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Order details and invoice show the same saved bill', (
    tester,
  ) async {
    final seeded = OrderStore.instance.all.first;
    OrderStore.instance.placeOrder(
      id: 'BILL_CONSISTENT',
      products: seeded.products,
      paymentMethod: 'cod',
      billSummary: const BillSummary(
        itemTotalPaise: 28000,
        foodGstPaise: 1400,
        deliveryPartnerFeePaise: 2400,
        deliveryGstPaise: 120,
        platformFeePaise: 1439,
        platformGstPaise: 270,
        payOnDeliveryFeePaise: 300,
        payOnDeliveryGstPaise: 72,
        totalGstPaise: 1862,
        otherChargesPaise: 4299,
        grandTotalPaise: 34161,
        cashRoundOffPaise: 39,
        finalAmountPayablePaise: 34200,
        paymentMethod: 'cod',
      ),
    );

    for (final screen in [
      const OrderDetailsScreen(orderId: 'BILL_CONSISTENT'),
      const InvoiceScreen(orderId: 'BILL_CONSISTENT'),
    ]) {
      await tester.pumpWidget(MaterialApp(home: screen));
      await _settle(tester);
      final listFinder = find.byType(ListView);
      final scrollFinder = listFinder.evaluate().isEmpty
          ? find.byType(SingleChildScrollView)
          : listFinder;
      await tester.drag(scrollFinder, const Offset(0, -500));
      await _settle(tester);
      expect(find.text('₹341.61'), findsOneWidget);
      expect(find.text('₹0.39'), findsOneWidget);
      expect(find.text('₹342.00'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('invoice_final_amount')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    }
  });

  test('PDF bytes start with %PDF', () async {
    SharedPreferences.setMockInitialValues({});
    OrderStore.resetForTests();
    final bytes = await InvoicePdfService.buildBytes('OXRO123457');
    expect(bytes.length, greaterThan(100));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
