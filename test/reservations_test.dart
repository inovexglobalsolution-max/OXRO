import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/reservation_tracking_screen.dart';
import 'package:oxro/features/dineout/presentation/screens/reservations_screen.dart';

Reservation _mock({
  required String id,
  ReservationStatus status = ReservationStatus.confirmed,
  int guests = 2,
  String slot = '8:00 PM',
}) {
  return Reservation(
    id: id,
    restaurantId: 'd_verandah',
    restaurantName: 'The Verandah',
    restaurantArea: 'Anna Nagar',
    imageUrl: 'assets/food/dining1.png',
    distanceKm: 2.1,
    guests: guests,
    slot: slot,
    date: '2026-11-17',
    status: status,
    createdAtMs: DateTime(2026, 11, 17, 18).millisecondsSinceEpoch,
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(Container());
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ReservationStore.resetForTests();
  });

  testWidgets('Empty state renders when no reservations', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ReservationsScreen()));
    await _settle(tester);

    expect(find.byKey(const ValueKey('reservations_empty')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reservations_list_scroll')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('List shows rows newest first with status pills', (tester) async {
    await ReservationStore.instance.add(
      _mock(id: 'bkg_older', guests: 2, slot: '7:00 PM'),
    );
    await ReservationStore.instance.add(
      _mock(
        id: 'bkg_newer',
        status: ReservationStatus.confirmed,
        guests: 4,
        slot: '8:30 PM',
      ),
    );
    await tester.pumpWidget(const MaterialApp(home: ReservationsScreen()));
    await _settle(tester);

    expect(
      find.byKey(const ValueKey('reservation_item_bkg_older')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('reservation_item_bkg_newer')),
      findsOneWidget,
    );
    expect(find.text('CONFIRMED'), findsNWidgets(2));
    expect(find.text('4 guests'), findsOneWidget);
    expect(find.textContaining('8:30 PM'), findsWidgets);

    // Tap a row → tracking screen.
    await tester.tap(find.byKey(const ValueKey('reservation_item_bkg_newer')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('reservation_track')), findsOneWidget);
    expect(find.text('The Verandah'), findsWidgets);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Cancel from list row flips pill and hides cancel button', (
    tester,
  ) async {
    await ReservationStore.instance.add(
      _mock(id: 'bkg_cancel', guests: 2, slot: '8:00 PM'),
    );
    await tester.pumpWidget(const MaterialApp(home: ReservationsScreen()));
    await _settle(tester);

    expect(
      find.byKey(const ValueKey('reservation_list_cancel_bkg_cancel')),
      findsOneWidget,
    );
    expect(find.text('CONFIRMED'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('reservation_list_cancel_bkg_cancel')),
    );
    await _settle(tester);

    // Confirm dialog → cancel booking.
    expect(
      find.byKey(const ValueKey('reservation_list_cancel_go')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('reservation_list_cancel_go')));
    await _settle(tester);

    expect(find.text('CANCELLED'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reservation_list_cancel_bkg_cancel')),
      findsNothing,
    );
    expect(
      ReservationStore.instance.all.single.status,
      ReservationStatus.cancelled,
    );
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Tracking screen: cancel button flips to cancelled state', (
    tester,
  ) async {
    final r = _mock(id: 'bkg_track_cancel', guests: 2, slot: '8:00 PM');
    await ReservationStore.instance.add(r);
    await tester.pumpWidget(
      MaterialApp(home: ReservationTrackingScreen(reservation: r)),
    );
    await _settle(tester);

    expect(find.text('CONFIRMED'), findsOneWidget);
    final cancelFinder = find.byKey(
      const ValueKey('reservation_cancel_with_reason'),
    );
    await tester.scrollUntilVisible(
      cancelFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _settle(tester);
    expect(cancelFinder, findsOneWidget);
    expect(find.byKey(const ValueKey('reservation_cancel')), findsNothing);

    await tester.tap(cancelFinder);
    await _settle(tester);
    expect(
      find.byKey(const ValueKey('cancel_reservation_screen')),
      findsOneWidget,
    );

    final confirmFinder = find.byKey(
      const ValueKey('cancel_reservation_confirm'),
    );
    await tester.scrollUntilVisible(
      confirmFinder,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await _settle(tester);
    await tester.tap(confirmFinder);
    await _settle(tester);
    expect(
      find.byKey(const ValueKey('cancel_confirmed_screen')),
      findsOneWidget,
    );

    Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
    await _settle(tester);

    expect(find.text('CANCELLED'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reservation_cancel_with_reason')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('reservation_track_cancelled')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('reservation_track_directions')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Reservations 320 no overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await ReservationStore.instance.add(
      _mock(id: 'bkg_320', guests: 2, slot: '8:00 PM'),
    );
    await tester.pumpWidget(const MaterialApp(home: ReservationsScreen()));
    await _settle(tester);
    expect(tester.takeException(), isNull, reason: 'list at 320');

    final r = ReservationStore.instance.all.first;
    await tester.pumpWidget(
      MaterialApp(home: ReservationTrackingScreen(reservation: r)),
    );
    await _settle(tester);
    expect(tester.takeException(), isNull, reason: 'tracking at 320');
    await _dispose(tester);
  });
}
