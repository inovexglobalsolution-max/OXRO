import 'dart:convert';

import 'package:oxro/app/api/api_client.dart';
import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/features/ai/data/ai_chat_store.dart';

class AiException implements Exception {
  const AiException(this.code, this.message);

  final String code;
  final String message;

  bool get notConfigured => code == 'ai_not_configured';

  @override
  String toString() => message;
}

/// Server-side LLM proxy. Flutter never holds an AI provider key.
class AiRepo {
  final ApiClient _client = ApiClient();

  Future<String> send(List<AiChatMessage> messages) async {
    if (!CustomerIdentity.networkEnabled) {
      throw const AiException(
        'ai_unavailable',
        'OXRO AI needs a network connection.',
      );
    }
    final res = await _client.post(
      '/ai/chat',
      body: {
        'customerId': CustomerIdentity.customerId,
        'messages': [
          for (final m in messages)
            {'role': m.isUser ? 'user' : 'assistant', 'content': m.text},
        ],
      },
    );
    Map<String, dynamic>? decoded;
    try {
      final value = jsonDecode(res.body);
      if (value is Map<String, dynamic>) decoded = value;
    } catch (_) {
      decoded = null;
    }
    if (res.statusCode != 200) {
      final error = decoded?['error'];
      if (error is Map<String, dynamic>) {
        throw AiException(
          (error['code'] as String?) ?? 'ai_error',
          (error['message'] as String?) ?? 'OXRO AI is unavailable right now.',
        );
      }
      if (error is String && error.isNotEmpty) {
        throw AiException('ai_error', error);
      }
      throw const AiException('ai_error', 'OXRO AI is unavailable right now.');
    }
    final reply = decoded?['reply'];
    if (reply is! String || reply.trim().isEmpty) {
      throw const AiException('ai_empty_reply', 'OXRO AI sent an empty reply.');
    }
    return reply.trim();
  }
}
