import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/app/repositories/order_repo.dart';
import 'package:oxro/features/orders/data/delivery_audio_service.dart';
import 'package:oxro/features/orders/data/delivery_instructions.dart';
import 'package:oxro/features/orders/data/delivery_instructions_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/screens/order_details_screen.dart';
import 'package:oxro/features/orders/presentation/screens/tracking_screen.dart';
import 'package:oxro/features/rider/presentation/screens/rider_cod_collect_screen.dart';

class _FakeAudioBackend implements DeliveryAudioBackend {
  bool granted = true;
  final List<String> calls = [];

  @override
  Future<bool> ensurePermission() async => granted;

  @override
  Future<String> start() async {
    calls.add('start');
    return 'fake-voice.m4a';
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
  }

  @override
  Future<void> cancel() async {
    calls.add('cancel');
  }

  @override
  Future<Uint8List> read(String path) async => Uint8List.fromList([1, 2, 3]);

  @override
  Future<void> play(String source, {required bool local}) async {
    calls.add('play:$source');
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
  }

  @override
  Future<void> dispose() async {}
}

late _FakeAudioBackend _audio;

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> reveal(WidgetTester tester, Finder finder) async {
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  final height = size.height;
  for (var i = 0; i < 10; i++) {
    final rect = tester.getRect(finder);
    if (rect.top >= 190 && rect.bottom <= height - 20) return;
    double delta;
    if (rect.top < 190) {
      delta = (190 - rect.top + 60).clamp(0.0, 420.0);
    } else {
      delta = -(rect.top - (height - 220)).clamp(0.0, 420.0);
    }
    await tester.dragFrom(
      Offset(size.width / 2, height * 0.75),
      Offset(0, delta),
    );
    await _settle(tester);
  }
}

Future<void> tapWhenVisible(WidgetTester tester, Finder finder) async {
  await reveal(tester, finder);
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OrderStore.resetForTests();
    DeliveryInstructionsStore.resetForTests();
    TrackingScreen.debugTrackingOverride = const LiveTracking(
      status: 'outForDelivery',
      estimatedArrivalMinutes: 12,
      partnerName: 'Rahul Kumar',
    );
    OrderRepo.debugTrackingOverride = null;
    OrderRepo.debugSaveInstructionsResult = true;
    _audio = _FakeAudioBackend();
    DeliveryAudioService.backendOverride = _audio;
    DeliveryAudioService.instance.localPath = null;
    DeliveryAudioService.instance.elapsedSeconds.value = 0;
    DeliveryAudioService.instance.recording.value = false;
    DeliveryAudioService.instance.playing.value = false;
  });

  tearDown(() {
    TrackingScreen.debugTrackingOverride = null;
    OrderRepo.debugTrackingOverride = null;
    OrderRepo.debugSaveInstructionsResult = null;
    DeliveryAudioService.backendOverride = null;
  });

  Future<void> pumpTracking(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: TrackingScreen(orderId: 'OXROTEST')),
    );
    await _settle(tester);
  }

  Future<void> expand(WidgetTester tester) async {
    final toggle = find.byKey(const ValueKey('track_instructions_toggle'));
    await tester.ensureVisible(toggle);
    await _settle(tester);
    await tapWhenVisible(tester, toggle);
    await _settle(tester);
  }

  Future<void> save(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('di_save'));
    await tester.ensureVisible(button);
    await _settle(tester);
    await tapWhenVisible(tester, button);
    await _settle(tester);
  }

  testWidgets('selects multiple instructions, saves and restores them', (
    tester,
  ) async {
    await pumpTracking(tester);
    await expand(tester);

    expect(find.byKey(const ValueKey('di_audio_tile')), findsOneWidget);
    expect(find.byKey(const ValueKey('di_door_tile')), findsOneWidget);
    expect(find.byKey(const ValueKey('di_guard_tile')), findsOneWidget);
    expect(find.byKey(const ValueKey('di_bell_tile')), findsOneWidget);
    expect(find.byKey(const ValueKey('di_custom_tile')), findsOneWidget);

    await tapWhenVisible(tester, find.byKey(const ValueKey('di_door_tile')));
    await _settle(tester);
    await tapWhenVisible(tester, find.byKey(const ValueKey('di_bell_tile')));
    await _settle(tester);
    await tapWhenVisible(tester, find.byKey(const ValueKey('di_custom_tile')));
    await _settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey('di_custom_field')),
      'Leave near the main gate',
    );
    await _settle(tester);
    await save(tester);

    final saved = DeliveryInstructionsStore.instance.get('OXROTEST');
    expect(saved.leaveAtDoor, isTrue);
    expect(saved.dontRingBell, isTrue);
    expect(saved.customInstruction, 'Leave near the main gate');
    expect(find.byKey(const ValueKey('di_door_tile')), findsNothing);
    expect(find.text('Delivery instructions saved'), findsOneWidget);
    expect(find.textContaining('Leave near the main gate'), findsOneWidget);

    await tester.pumpWidget(Container());
    await pumpTracking(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('track_instructions_card')),
        matching: find.textContaining('Leave at Door'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('guard and door are mutually exclusive', (tester) async {
    await pumpTracking(tester);
    await expand(tester);
    await tapWhenVisible(tester, find.byKey(const ValueKey('di_door_tile')));
    await _settle(tester);
    await tapWhenVisible(tester, find.byKey(const ValueKey('di_guard_tile')));
    await _settle(tester);
    await save(tester);

    final saved = DeliveryInstructionsStore.instance.get('OXROTEST');
    expect(saved.leaveAtDoor, isFalse);
    expect(saved.leaveWithGuard, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('records, plays, pauses and deletes real audio', (tester) async {
    await pumpTracking(tester);
    await expand(tester);

    await tapWhenVisible(tester, find.byKey(const ValueKey('di_audio_tile')));
    await _settle(tester);
    expect(_audio.calls, contains('start'));
    expect(find.byKey(const ValueKey('di_stop')), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await _settle(tester);
    expect(
      find.textContaining(RegExp(r'Recording\.\.\. 00:0[1-9]')),
      findsOneWidget,
    );

    await tapWhenVisible(tester, find.byKey(const ValueKey('di_stop')));
    await _settle(tester);
    expect(_audio.calls, contains('stop'));
    expect(find.byKey(const ValueKey('di_play')), findsOneWidget);
    expect(find.byKey(const ValueKey('di_delete')), findsOneWidget);
    expect(find.byKey(const ValueKey('di_rerecord')), findsOneWidget);

    await tapWhenVisible(tester, find.byKey(const ValueKey('di_play')));
    await _settle(tester);
    expect(_audio.calls, contains('play:fake-voice.m4a'));
    expect(find.byKey(const ValueKey('di_pause')), findsOneWidget);

    await tapWhenVisible(tester, find.byKey(const ValueKey('di_pause')));
    await _settle(tester);
    expect(_audio.calls, contains('pause'));

    await tapWhenVisible(tester, find.byKey(const ValueKey('di_delete')));
    await _settle(tester);
    expect(_audio.calls, contains('cancel'));
    expect(find.byKey(const ValueKey('di_play')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('denied microphone permission shows a clear message', (
    tester,
  ) async {
    _audio.granted = false;
    await pumpTracking(tester);
    await expand(tester);
    await tapWhenVisible(tester, find.byKey(const ValueKey('di_audio_tile')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('di_error')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('di_error'))).data,
      'Microphone permission is required to record a delivery instruction.',
    );
    expect(find.byKey(const ValueKey('di_stop')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('save failure keeps the editor open for retry', (tester) async {
    OrderRepo.debugSaveInstructionsResult = false;
    await pumpTracking(tester);
    await expand(tester);
    await tapWhenVisible(tester, find.byKey(const ValueKey('di_door_tile')));
    await _settle(tester);
    await save(tester);
    expect(
      find.text('Could not save instructions. Please retry.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('di_save')), findsOneWidget);
    expect(DeliveryInstructionsStore.instance.get('OXROTEST').hasAny, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('custom tile without text is rejected', (tester) async {
    await pumpTracking(tester);
    await expand(tester);
    await tapWhenVisible(tester, find.byKey(const ValueKey('di_custom_tile')));
    await _settle(tester);
    await save(tester);
    expect(
      find.text('Enter a custom instruction or deselect Custom Instruction'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('details shows saved instructions with playable audio', (
    tester,
  ) async {
    await DeliveryInstructionsStore.instance.apply(
      'OXROTEST',
      const DeliveryInstructions(
        recordAudio: true,
        audioUrl: 'https://example.in/voice.m4a',
        audioDurationMs: 3000,
        leaveAtDoor: true,
        dontRingBell: true,
        customInstruction: 'Leave near the main gate',
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(home: OrderDetailsScreen(orderId: 'OXROTEST')),
    );
    await _settle(tester);

    expect(
      find.byKey(const ValueKey('details_delivery_instructions')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('details_play_audio')), findsOneWidget);
    expect(find.textContaining('Leave at Door'), findsOneWidget);
    expect(find.textContaining("Don't Ring Bell"), findsOneWidget);
    expect(find.textContaining('Leave near the main gate'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('partner panel loads instructions and plays the voice note', (
    tester,
  ) async {
    OrderRepo.debugTrackingOverride = const LiveTracking(
      status: 'outForDelivery',
      estimatedArrivalMinutes: 10,
      deliveryInstructions: 'Voice instruction, Leave at Door',
      deliveryInstructionDetails: DeliveryInstructions(
        recordAudio: true,
        audioUrl: 'https://example.in/voice.m4a',
        audioDurationMs: 5000,
        leaveAtDoor: true,
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(home: RiderCodCollectScreen(orderId: 'OXROTEST')),
    );
    await _settle(tester);

    expect(
      find.byKey(const ValueKey('rider_instructions_card')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('rider_instruction_door')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('rider_play_audio')), findsOneWidget);
    await tapWhenVisible(
      tester,
      find.byKey(const ValueKey('rider_play_audio')),
    );
    await _settle(tester);
    expect(_audio.calls, contains('play:https://example.in/voice.m4a'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('expanded editor fits a 320px phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpTracking(tester);
    await expand(tester);
    await tapWhenVisible(tester, find.byKey(const ValueKey('di_custom_tile')));
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });
}
