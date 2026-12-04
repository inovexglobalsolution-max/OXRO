import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:oxro/features/auth/presentation/screens/login_screen.dart';
import 'package:oxro/features/location/presentation/screens/location_screen.dart';

void main() {
  testWidgets('enable location granted lands on login screen', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: LocationScreen(
          requestPermission: () async => LocationPermission.whileInUse,
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Enable Location'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets(
    'enable location denied shows message and maybe later goes login',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: LocationScreen(
            requestPermission: () async => LocationPermission.denied,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Enable Location'));
      await tester.pump();

      expect(
        find.textContaining('Location access was not granted'),
        findsOneWidget,
      );
      final maybeLater = find.text('Maybe Later');
      await tester.ensureVisible(maybeLater);
      await tester.tap(maybeLater, warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );
}
