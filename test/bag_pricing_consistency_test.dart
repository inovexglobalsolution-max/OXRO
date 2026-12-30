import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/app/repositories/order_repo.dart';
import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/bag/presentation/screens/bag_screen.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/bill_summary.dart';
import 'package:oxro/features/premium/data/premium_store.dart';

/// Mirrors the reported screenshot: 3 x ₹219 momos (₹657 item total,
/// ₹309 saved vs MRP) with a backend final payable of ₹742 — while the
/// local estimate differs. All three To Pay surfaces must show ₹742.
const _momos = Product(
  id: 501,
  name: 'Ghee Roast Veg Momos - Regular',
  brand: 'Momo Magic',
  price: 219,
  mrp: 322,
  rating: 4.6,
  reviews: 120,
  icon: Icons.restaurant_menu,
  colors: [Colors.orange, Colors.deepOrange],
);

const _quote = BillSummary(
  itemTotalPaise: 65700,
  foodGstPaise: 1400,
  deliveryPartnerFeePaise: 3300,
  deliveryGstPaise: 165,
  platformFeePaise: 1439,
  platformGstPaise: 270,
  payOnDeliveryFeePaise: 0,
  payOnDeliveryGstPaise: 0,
  totalGstPaise: 3720,
  otherChargesPaise: 4739,
  grandTotalPaise: 74161,
  cashRoundOffPaise: 39,
  finalAmountPayablePaise: 74200,
  paymentMethod: 'upi',
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _expandBill(WidgetTester tester) async {
  final toggle = find.byKey(const ValueKey('bag_bill_toggle'));
  await tester.dragUntilVisible(
    toggle,
    find.byKey(const ValueKey('bag_lines')),
    const Offset(0, -260),
  );
  await _settle(tester);
  await tester.drag(
    find.byKey(const ValueKey('bag_lines')),
    const Offset(0, -120),
  );
  await _settle(tester);
  await tester.tap(toggle);
  await _settle(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CartStore.resetForTests();
    PaymentStore.resetForTests();
    PremiumStore.resetForTests();
    AddressStore.resetForTests();
    OrderRepo.debugQuoteOverride = _quote;
  });

  tearDown(() => OrderRepo.debugQuoteOverride = null);

  testWidgets('header, bill To Pay and sticky bar share the server total', (
    tester,
  ) async {
    CartStore.instance.add(_momos);
    CartStore.instance.increment(_momos.id);
    CartStore.instance.increment(_momos.id);
    expect(CartStore.instance.count, 3);
    expect(CartStore.instance.savings, 309);
    // Local estimate must NOT be what the UI shows.
    expect(
      PaymentStore.instance.quoteForItemsTotal(657).grandTotalPaise,
      isNot(74200),
    );

    await tester.pumpWidget(MaterialApp(home: BagScreen(onShopNow: () {})));
    await _settle(tester);

    // Bottom sticky To Pay beside Place Order.
    expect(find.byKey(const ValueKey('bag_bar_total_74200')), findsOneWidget);
    expect(find.text('₹742'), findsWidgets);

    // Header Total Bill amount (same value).
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('bag_bill_toggle')),
      find.byKey(const ValueKey('bag_lines')),
      const Offset(0, -260),
    );
    await _settle(tester);
    expect(find.byKey(const ValueKey('bag_bill_total_74200')), findsOneWidget);

    // Saved amount fully visible — no ellipsis widget.
    final saved = tester.widget<Text>(find.text('saved ₹309'));
    expect(saved.overflow, isNot(TextOverflow.ellipsis));

    // Dish name fully visible — wraps, never truncated.
    await _expandBill(tester);
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('bag_total_74200')),
      find.byKey(const ValueKey('bag_lines')),
      const Offset(0, -260),
    );
    await _settle(tester);
    expect(find.byKey(const ValueKey('bag_total_74200')), findsOneWidget);
    final dish = tester.widget<Text>(
      find.text('3 x Ghee Roast Veg Momos - Regular'),
    );
    expect(dish.overflow, isNot(TextOverflow.ellipsis));
    expect(find.textContaining('₹657'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(Container());
  });

  testWidgets('saved text and dish name fit a 320px screen', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    CartStore.instance.add(_momos);
    CartStore.instance.increment(_momos.id);
    CartStore.instance.increment(_momos.id);
    await tester.pumpWidget(MaterialApp(home: BagScreen(onShopNow: () {})));
    await _settle(tester);
    await _expandBill(tester);

    expect(find.text('saved ₹309'), findsOneWidget);
    expect(find.text('3 x Ghee Roast Veg Momos - Regular'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'overflow at 320');
    await tester.pumpWidget(Container());
  });
}
