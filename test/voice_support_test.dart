import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/app/repositories/voice_repo.dart';
import 'package:oxro/features/help/data/support_store.dart';
import 'package:oxro/features/help/presentation/screens/help_screen.dart';
import 'package:oxro/features/help/presentation/screens/support_request_screen.dart';
import 'package:oxro/features/orders/data/order_store.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SupportStore.resetForTests();
    OrderStore.resetForTests();
    VoiceRepo.resetForTests();
    VoiceRepo.debugSkipPolling = true;
  });

  tearDown(() => VoiceRepo.resetForTests());

  testWidgets('TEST 1: Help opens AI voice support with one call button', (
    tester,
  ) async {
    VoiceRepo.debugCallResult = const VoiceCallState(
      VoiceStatus.calling,
      'Calling you shortly — please answer your phone',
      callId: 'call_test_1',
    );
    await tester.pumpWidget(const MaterialApp(home: HelpScreen()));
    await _settle(tester);

    expect(find.byKey(const ValueKey('voice_support_card')), findsOneWidget);
    expect(find.text('OXRO AI Voice Support'), findsOneWidget);
    expect(
      find.text(
        'Talk to our AI support assistant in Tamil, Tanglish or English.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('voice_call_button')), findsOneWidget);
    expect(find.text('Call AI Support'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('voice_call_button')));
    await _settle(tester);

    expect(find.byKey(const ValueKey('voice_call_status')), findsOneWidget);
    expect(find.textContaining('Calling you shortly'), findsOneWidget);
    expect(find.byKey(const ValueKey('voice_call_done')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TEST 8: human support raises an escalation', (tester) async {
    VoiceRepo.debugCallResult = const VoiceCallState(
      VoiceStatus.escalated,
      'Your request was passed to a human support executive',
    );
    await tester.pumpWidget(const MaterialApp(home: HelpScreen()));
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('voice_human_button')));
    await _settle(tester);

    expect(
      find.text('Your request was passed to a human support executive'),
      findsOneWidget,
    );
    expect(
      find.textContaining('A priority request has been raised'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('voice_call_done')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TEST 9: complaint with callback confirms after submit', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: SupportRequestScreen(orderId: 'OXRO123457')),
    );
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('issue_category_delayed')));
    await tester.tap(find.byKey(const ValueKey('issue_callback_toggle')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('issue_submit')));
    await _settle(tester);

    expect(find.byKey(const ValueKey('issue_success')), findsOneWidget);
    expect(find.byKey(const ValueKey('issue_callback_note')), findsOneWidget);
    expect(SupportStore.instance.recent.single.requestCallback, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('complaint failure does not show a fake confirmation', (
    tester,
  ) async {
    SupportStore.debugOnlineResult = false;
    addTearDown(() => SupportStore.debugOnlineResult = null);
    await tester.pumpWidget(
      const MaterialApp(home: SupportRequestScreen(orderId: 'OXRO123457')),
    );
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('issue_category_delayed')));
    await tester.tap(find.byKey(const ValueKey('issue_submit')));
    await _settle(tester);

    expect(find.byKey(const ValueKey('issue_success')), findsNothing);
    expect(find.byKey(const ValueKey('issue_screen')), findsOneWidget);
    expect(SupportStore.instance.recent, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TEST 10: failed call shows retry, never a connected state', (
    tester,
  ) async {
    VoiceRepo.debugCallResult = const VoiceCallState(
      VoiceStatus.error,
      'Could not start the call — try again',
    );
    await tester.pumpWidget(const MaterialApp(home: HelpScreen()));
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('voice_call_button')));
    await _settle(tester);

    expect(find.byKey(const ValueKey('voice_call_retry')), findsOneWidget);
    expect(find.text('Connecting to our AI assistant'), findsOneWidget);
    expect(find.textContaining('Connected'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('voice support card fits a 320px phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: HelpScreen()));
    await _settle(tester);
    expect(find.byKey(const ValueKey('voice_support_card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
