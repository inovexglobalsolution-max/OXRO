import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oxro/features/auth/presentation/screens/login_screen.dart';
import 'package:oxro/features/notifications/data/notification_store.dart';
import 'package:oxro/features/notifications/presentation/screens/notification_permission_screen.dart';

void main() {
  tearDown(NotifStore.resetForTests);

  testWidgets('enable notifications routes to login and stores enabled state', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: NotificationPermissionScreen()),
    );
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.tap(find.byKey(const ValueKey('notif_perm_enable')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(NotifStore.instance.enabled, isTrue);
  });

  testWidgets('not now routes to login and stores declined state', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: NotificationPermissionScreen()),
    );
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.tap(find.byKey(const ValueKey('notif_perm_skip')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(NotifStore.instance.enabled, isFalse);
  });
}
