import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    expect(find.text('OXRO123457'), findsOneWidget);
    await _dispose(tester);

    await tester.pumpWidget(
      const MaterialApp(home: OrderDetailsScreen(orderId: 'OXRO123456')),
    );
    await _settle(tester);
    expect(find.text('OXRO123456'), findsOneWidget);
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

  test('PDF bytes start with %PDF', () async {
    SharedPreferences.setMockInitialValues({});
    OrderStore.resetForTests();
    final bytes = await InvoicePdfService.buildBytes('OXRO123457');
    expect(bytes.length, greaterThan(100));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
