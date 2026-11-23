import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oxro/app/repositories/ai_repo.dart';
import 'package:oxro/features/ai/data/ai_chat_store.dart';
import 'package:oxro/features/ai/presentation/screens/ai_chat_screen.dart';

class _FakeAiRepo extends AiRepo {
  _FakeAiRepo({this.reply = '', this.error});

  final String reply;
  final AiException? error;

  @override
  Future<String> send(List<AiChatMessage> messages) async {
    final failure = error;
    if (failure != null) throw failure;
    return reply;
  }
}

void main() {
  testWidgets('sends a prompt and shows the real backend reply', (
    tester,
  ) async {
    final store = AiChatStore(
      repo: _FakeAiRepo(reply: 'BBQ Nation try pannunga — best grill in town.'),
    );
    addTearDown(store.dispose);

    await tester.pumpWidget(MaterialApp(home: AiChatScreen(store: store)));
    expect(find.byKey(const ValueKey('ai_chat_screen')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('ai_chat_input')),
      'Dinner suggest pannu',
    );
    await tester.tap(find.byKey(const ValueKey('ai_chat_send')));
    await tester.pumpAndSettle();

    expect(find.text('Dinner suggest pannu'), findsOneWidget);
    expect(
      find.text('BBQ Nation try pannunga — best grill in town.'),
      findsOneWidget,
    );
    expect(store.messages.length, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the not-configured state without faking a reply', (
    tester,
  ) async {
    final store = AiChatStore(
      repo: _FakeAiRepo(
        error: const AiException(
          'ai_not_configured',
          'OXRO AI is not configured on the server',
        ),
      ),
    );
    addTearDown(store.dispose);

    await tester.pumpWidget(MaterialApp(home: AiChatScreen(store: store)));
    await tester.enterText(
      find.byKey(const ValueKey('ai_chat_input')),
      'Hello',
    );
    await tester.tap(find.byKey(const ValueKey('ai_chat_send')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('ai_chat_error')), findsOneWidget);
    expect(find.textContaining('not configured'), findsOneWidget);
    expect(store.notConfigured, isTrue);
    expect(store.messages.length, 2);
  });

  testWidgets('suggestion chip sends a prompt', (tester) async {
    final store = AiChatStore(
      repo: _FakeAiRepo(reply: 'Try Paradise Biryani.'),
    );
    addTearDown(store.dispose);

    await tester.pumpWidget(MaterialApp(home: AiChatScreen(store: store)));
    await tester.tap(find.byKey(const ValueKey('ai_suggestion_0')));
    await tester.pumpAndSettle();

    expect(find.text('Try Paradise Biryani.'), findsOneWidget);
  });
}
