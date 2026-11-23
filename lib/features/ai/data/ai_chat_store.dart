import 'package:flutter/foundation.dart';

import 'package:oxro/app/repositories/ai_repo.dart';

class AiChatMessage {
  const AiChatMessage({required this.text, required this.isUser});

  final String text;
  final bool isUser;
}

/// Session-only OXRO AI conversation. Replies come from the backend LLM
/// proxy; this store never fabricates an AI answer.
class AiChatStore extends ChangeNotifier {
  AiChatStore({AiRepo? repo}) : _repo = repo ?? AiRepo();

  final AiRepo _repo;
  final List<AiChatMessage> _messages = [
    const AiChatMessage(
      text:
          'Vanakkam! Naan OXRO AI. Food discovery, offers, orders or '
          'delivery — enna help venum?',
      isUser: false,
    ),
  ];
  bool _sending = false;
  String? _error;
  String? _lastPrompt;
  bool _notConfigured = false;

  List<AiChatMessage> get messages => List.unmodifiable(_messages);
  bool get sending => _sending;
  String? get error => _error;
  bool get notConfigured => _notConfigured;
  bool get canRetry => _lastPrompt != null && !_sending;

  Future<void> send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _sending) return;
    _lastPrompt = text;
    _error = null;
    _notConfigured = false;
    _messages.add(AiChatMessage(text: text, isUser: true));
    _sending = true;
    notifyListeners();
    try {
      final reply = await _repo.send(_messages);
      _messages.add(AiChatMessage(text: reply, isUser: false));
    } on AiException catch (e) {
      _error = e.message;
      _notConfigured = e.notConfigured;
    } catch (_) {
      _error = 'OXRO AI is unavailable right now. Please try again.';
    } finally {
      _sending = false;
      notifyListeners();
    }
  }

  Future<void> retry() async {
    final prompt = _lastPrompt;
    if (prompt == null || _sending) return;
    // Drop the failed user bubble so retry does not duplicate it.
    if (_messages.isNotEmpty && _messages.last.isUser) {
      _messages.removeLast();
    }
    await send(prompt);
  }

  @visibleForTesting
  void addAssistantForTests(String text) {
    _messages.add(AiChatMessage(text: text, isUser: false));
    notifyListeners();
  }
}
