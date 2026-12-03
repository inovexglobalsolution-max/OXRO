import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/app/widgets/payment_route_sheet.dart';

void main() {
  testWidgets('payment route chooser opens and returns the picked UPI app', (
    tester,
  ) async {
    late Future<String?> picked;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const ValueKey('open_routes'),
              onPressed: () {
                picked = showPaymentRouteSheet(
                  context,
                  amountPaise: 10000,
                  title: 'Add money via',
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('open_routes')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('payment_route_gpay')), findsOneWidget);
    expect(find.byKey(const ValueKey('payment_route_phonepe')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('payment_route_gpay')));
    await tester.pumpAndSettle();

    expect(await picked, 'gpay');
  });
}
