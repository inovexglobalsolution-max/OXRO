import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/app/data/dining_dates.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/dineout_detail_screen.dart';
import 'package:oxro/features/dineout/presentation/screens/dineout_screen.dart';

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

  test('Reservation store keeps newest first + trims to 20', () async {
    expect(ReservationStore.instance.all, isEmpty);
    for (var i = 0; i < 22; i++) {
      await ReservationStore.instance.add(
        Reservation(
          id: 'bkg_$i',
          restaurantId: 'd_verandah',
          restaurantName: 'The Verandah',
          restaurantArea: 'Anna Nagar',
          imageUrl: 'x',
          distanceKm: 2.1,
          guests: 2,
          slot: '7:00 PM',
          date: '2026-11-17',
          status: ReservationStatus.confirmed,
          createdAtMs: i,
        ),
      );
    }
    final all = ReservationStore.instance.all;
    expect(all.length, 20);
    expect(all.first.id, 'bkg_21');
    expect(ReservationStore.instance.latest!.id, 'bkg_21');
    ReservationStore.resetForTests();
    expect(ReservationStore.instance.all, isEmpty);
  });

  test('Reservation JSON round-trip preserves status', () {
    const r = Reservation(
      id: 'bkg_42',
      restaurantId: 'd_basil_bloom',
      restaurantName: 'Basil Bloom',
      restaurantArea: 'Adyar',
      imageUrl: 'y',
      distanceKm: 5.2,
      guests: 4,
      slot: '8:00 PM',
      date: '2026-11-18',
      status: ReservationStatus.confirmed,
      createdAtMs: 42,
    );
    final back = Reservation.fromJson(r.toJson());
    expect(back.id, r.id);
    expect(back.guests, 4);
    expect(back.slot, '8:00 PM');
    expect(back.date, '2026-11-18');
    expect(back.dateLabel, '18 Nov');
    expect(back.status, ReservationStatus.confirmed);
    expect(back.isConfirmed, isTrue);
  });

  testWidgets('Book → celebration pop → tracking screen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DineoutScreen()));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('dineout_card_d_verandah')));
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('dineout_book')));
    await _settle(tester);

    // Celebration pop.
    expect(
      find.byKey(const ValueKey('reservation_success_tick')),
      findsOneWidget,
    );
    expect(find.text('TABLE BOOKED!'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reservation_success_restaurant')),
      findsOneWidget,
    );
    expect(find.text('The Verandah'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reservation_success_guests')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('reservation_success_slot')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('reservation_success_ref')),
      findsOneWidget,
    );
    expect(find.text('₹0'), findsWidgets);
    expect(
      find.byKey(const ValueKey('reservation_view_track')),
      findsOneWidget,
    );

    expect(
      find.byKey(const ValueKey('reservation_success_date')),
      findsOneWidget,
    );

    // Tap-to-continue → tracking screen.
    await tester.tap(find.byKey(const ValueKey('reservation_view_track')));
    await _settle(tester);

    expect(find.byKey(const ValueKey('reservation_track')), findsOneWidget);
    expect(find.text('The Verandah'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reservation_track_status')),
      findsOneWidget,
    );
    expect(find.text('CONFIRMED'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reservation_track_guests')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('reservation_track_slot')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('reservation_track_date')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('reservation_track_ref')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('reservation_track_step_0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('reservation_track_step_1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('reservation_track_step_2')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('reservation_track_directions')),
      findsOneWidget,
    );

    // Reservation persisted locally.
    expect(ReservationStore.instance.all, isNotEmpty);
    expect(ReservationStore.instance.latest!.date, threeDays().first.isoDate);
    expect(ReservationStore.instance.latest!.restaurantId, 'd_verandah');
    expect(ReservationStore.instance.latest!.isConfirmed, isTrue);

    // Back lands on the dineout listing (first route kept on stack).
    await tester.tap(find.byKey(const ValueKey('reservation_track_back')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('dineout_screen')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('Back from celebration pops without booking again', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: DineoutDetailScreen(restaurantId: 'd_verandah')),
    );
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('dineout_book')));
    await _settle(tester);
    expect(ReservationStore.instance.all.length, 1);

    // "View Reservation" → tracking screen → back lands on the detail screen.
    await tester.tap(find.byKey(const ValueKey('reservation_view_track')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('reservation_track')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reservation_track_back')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('dineout_detail_screen')), findsOneWidget);
    expect(ReservationStore.instance.all.length, 1);
    await _dispose(tester);
  });

  testWidgets('Booking for tomorrow stores tomorrow ISO date', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: DineoutDetailScreen(restaurantId: 'd_verandah')),
    );
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('dineout_date_1')));
    await _settle(tester);
    final tomorrowLabel = threeDays()[1].chipLabel;
    expect(find.textContaining(tomorrowLabel), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('dineout_book')));
    await _settle(tester);
    expect(ReservationStore.instance.latest!.date, threeDays()[1].isoDate);
    await _dispose(tester);
  });

  testWidgets('Reservation screens 320 no overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(home: DineoutDetailScreen(restaurantId: 'd_verandah')),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('dineout_book')));
    await _settle(tester);
    expect(tester.takeException(), isNull, reason: 'success screen at 320');

    await tester.tap(find.byKey(const ValueKey('reservation_view_track')));
    await _settle(tester);
    expect(tester.takeException(), isNull, reason: 'tracking screen at 320');
    await _dispose(tester);
  });
}
