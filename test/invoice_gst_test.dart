import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/orders/data/bill_summary.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/screens/invoice_screen.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _dispose(WidgetTester t) async => t.pumpWidget(Container());

const _refSummary = BillSummary(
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
  foodGstBps: 500,
  deliveryGstBps: 500,
  platformGstBps: 1800,
  payOnDeliveryGstBps: 1800,
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    OrderStore.resetForTests();
  });
  tearDown(OrderStore.resetForTests);

  testWidgets('Bill Summary shows the supplied reference set', (tester) async {
    final seeded = OrderStore.instance.all.first;
    OrderStore.instance.placeOrder(
      id: 'GST_REF',
      products: seeded.products,
      paymentMethod: 'cod',
      billSummary: _refSummary,
    );

    await tester.pumpWidget(
      const MaterialApp(home: InvoiceScreen(orderId: 'GST_REF')),
    );
    await _settle(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await _settle(tester);

    expect(find.text('Item total'), findsOneWidget);
    expect(find.text('GST (govt. taxes)'), findsOneWidget);
    expect(find.text('Delivery partner fee'), findsOneWidget);
    expect(find.text('Platform fee'), findsOneWidget);
    expect(find.text('Pay on delivery fee'), findsOneWidget);
    expect(find.text('Other Charges'), findsNothing);
    expect(find.text('Grand Total'), findsOneWidget);
    expect(find.text('Cash Round Off'), findsOneWidget);
    expect(find.text('To pay'), findsOneWidget);

    expect(find.text('₹280.00'), findsOneWidget);
    expect(find.text('₹18.62'), findsOneWidget);
    expect(find.text('₹24.00'), findsWidgets);
    expect(find.text('₹14.39'), findsOneWidget);
    expect(find.text('₹3.00'), findsOneWidget);
    expect(find.text('₹41.39'), findsNothing);
    expect(find.text('₹341.61'), findsOneWidget);
    expect(find.text('₹0.39'), findsOneWidget);
    expect(find.text('₹342.00'), findsOneWidget);

    expect(find.text('Small Cart Fee'), findsNothing);
    expect(find.text('Product Discount'), findsNothing);
    expect(find.byKey(const ValueKey('invoice_final_amount')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Invoice hides the detailed GST breakdown', (tester) async {
    final seeded = OrderStore.instance.all.first;
    OrderStore.instance.placeOrder(
      id: 'GST_REF2',
      products: seeded.products,
      paymentMethod: 'cod',
      billSummary: _refSummary,
    );

    await tester.pumpWidget(
      const MaterialApp(home: InvoiceScreen(orderId: 'GST_REF2')),
    );
    await _settle(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await _settle(tester);

    expect(find.text('GST Calculation'), findsNothing);
    expect(find.text('Food GST (5%)'), findsNothing);
    expect(find.text('Delivery GST (5%)'), findsNothing);
    expect(find.text('Platform GST (18%)'), findsNothing);
    expect(find.text('Pay on Delivery GST (18%)'), findsNothing);
    expect(find.byKey(const ValueKey('invoice_gst_toggle')), findsNothing);
    expect(find.byKey(const ValueKey('invoice_gst_food')), findsNothing);
    expect(find.byKey(const ValueKey('invoice_gst_delivery')), findsNothing);
    expect(find.byKey(const ValueKey('invoice_gst_platform')), findsNothing);
    expect(find.byKey(const ValueKey('invoice_gst_cod')), findsNothing);
    expect(find.text('GST (govt. taxes)'), findsOneWidget);
    expect(find.text('₹18.62'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });
}
