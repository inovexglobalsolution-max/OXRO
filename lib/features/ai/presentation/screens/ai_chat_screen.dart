import 'package:flutter/material.dart';

import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/features/ai/data/ai_chat_store.dart';

/// OXRO AI — premium assistant chat backed by the server LLM proxy.
class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key, this.store});

  final AiChatStore? store;

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  late final AiChatStore _store = widget.store ?? AiChatStore();
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _owned = false;

  static const _suggestions = [
    'Best biryani near me',
    'Today offers enna?',
    'Track my order',
    'Veg dinner suggest pannu',
  ];

  @override
  void initState() {
    super.initState();
    _owned = widget.store == null;
    _store.addListener(_onStoreChanged);
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    if (_owned) _store.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  void _scrollToEnd() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent + 80,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _send([String? preset]) async {
    final text = preset ?? _input.text;
    if (text.trim().isEmpty || _store.sending) return;
    _input.clear();
    FocusScope.of(context).unfocus();
    await _store.send(text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('ai_chat_screen'),
      backgroundColor: Colors.white,
      body: Column(
        children: [
          _header(context),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(context.padX, 18, context.padX, 10),
              itemCount: _store.messages.length + (_store.sending ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= _store.messages.length) {
                  return const _TypingBubble();
                }
                return _MessageBubble(message: _store.messages[index]);
              },
            ),
          ),
          if (_store.messages.length == 1 && !_store.sending)
            _suggestionsRail(context),
          if (_store.error != null) _errorCard(context),
          _composer(context),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: OxroColors.royalBlue,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(context.padX, 10, context.padX, 20),
          child: Row(
            children: [
              _BackButton(onTap: () => Navigator.of(context).maybePop()),
              const SizedBox(width: 12),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OXRO AI',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.2,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Your food & delivery assistant',
                      style: TextStyle(
                        color: Color(0xFFCFE0FF),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white24),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bolt_rounded, color: Colors.white, size: 13),
                    SizedBox(width: 3),
                    Text(
                      'AI',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _suggestionsRail(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: context.padX),
        itemCount: _suggestions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final text = _suggestions[i];
          return GestureDetector(
            key: ValueKey('ai_suggestion_$i'),
            onTap: () => _send(text),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: OxroColors.lightGrey,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: OxroColors.border),
              ),
              child: Text(
                text,
                style: const TextStyle(
                  color: OxroColors.royalBlue,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _errorCard(BuildContext context) {
    final notConfigured = _store.notConfigured;
    return Container(
      key: const ValueKey('ai_chat_error'),
      margin: EdgeInsets.fromLTRB(context.padX, 8, context.padX, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: notConfigured
            ? const Color(0xFFFFF7E8)
            : const Color(0xFFFFEEEE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: notConfigured
              ? const Color(0xFFF1D79A)
              : const Color(0xFFFFC9C9),
        ),
      ),
      child: Row(
        children: [
          Icon(
            notConfigured
                ? Icons.info_outline_rounded
                : Icons.error_outline_rounded,
            size: 18,
            color: notConfigured
                ? const Color(0xFF9A6B00)
                : const Color(0xFFB42318),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              notConfigured
                  ? 'OXRO AI is not configured yet. Add an AI provider key '
                        'on the backend to enable live replies.'
                  : _store.error!,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: notConfigured
                    ? const Color(0xFF7A5400)
                    : const Color(0xFFB42318),
              ),
            ),
          ),
          if (!notConfigured)
            TextButton(
              key: const ValueKey('ai_chat_retry'),
              onPressed: _store.canRetry ? _store.retry : null,
              style: TextButton.styleFrom(
                foregroundColor: OxroColors.royalBlue,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
              ),
              child: const Text(
                'Retry',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }

  Widget _composer(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(context.padX, 8, context.padX, 10),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: OxroColors.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: OxroColors.lightGrey,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: OxroColors.border),
                ),
                child: TextField(
                  key: const ValueKey('ai_chat_input'),
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: OxroColors.charcoal,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Ask OXRO AI…',
                    hintStyle: TextStyle(color: OxroColors.muted, fontSize: 13),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            GestureDetector(
              key: const ValueKey('ai_chat_send'),
              onTap: _store.sending ? null : () => _send(),
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _store.sending
                      ? OxroColors.muted
                      : OxroColors.royalBlue,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: OxroColors.royalBlue.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.arrow_upward_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: const Icon(
          Icons.arrow_back_rounded,
          color: Colors.white,
          size: 20,
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final AiChatMessage message;

  @override
  Widget build(BuildContext context) {
    final user = message.isUser;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: user
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!user) ...[
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                color: OxroColors.royalBlue,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 15,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: user ? OxroColors.royalBlue : OxroColors.lightGrey,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(user ? 16 : 4),
                  bottomRight: Radius.circular(user ? 4 : 16),
                ),
                border: user ? null : Border.all(color: OxroColors.border),
              ),
              child: Text(
                message.text,
                style: TextStyle(
                  color: user ? Colors.white : OxroColors.charcoal,
                  fontSize: 13.5,
                  height: 1.42,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: OxroColors.royalBlue,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 15,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            key: const ValueKey('ai_chat_typing'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: OxroColors.lightGrey,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: OxroColors.border),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: OxroColors.royalBlue,
                  ),
                ),
                SizedBox(width: 8),
                Text(
                  'OXRO AI is typing…',
                  style: TextStyle(
                    color: OxroColors.muted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
