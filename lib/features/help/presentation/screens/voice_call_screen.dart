import 'dart:async';

import 'package:flutter/material.dart';

import 'package:oxro/app/repositories/voice_repo.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';

class VoiceCallScreen extends StatefulWidget {
  const VoiceCallScreen({
    super.key,
    required this.kind,
    this.orderId,
    this.ticketId,
  });

  final String kind;
  final String? orderId;
  final String? ticketId;

  @override
  State<VoiceCallScreen> createState() => _VoiceCallScreenState();
}

class _VoiceCallScreenState extends State<VoiceCallScreen> {
  final VoiceRepo _repo = VoiceRepo();
  VoiceCallState? _state;
  Timer? _poller;
  int _polls = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    _poller?.cancel();
    if (!mounted) return;
    setState(() => _state = null);
    final result = await _repo.call(
      kind: widget.kind,
      orderId: widget.orderId,
      ticketId: widget.ticketId,
    );
    if (!mounted) return;
    setState(() => _state = result);
    if (result.isPending && result.callId != null) {
      _beginPolling(result.callId!);
    }
  }

  void _beginPolling(String callId) {
    if (VoiceRepo.debugSkipPolling) return;
    _polls = 0;
    _poller?.cancel();
    _poller = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (_polls >= 30 || !mounted) {
        timer.cancel();
        return;
      }
      _polls++;
      final next = await _repo.status(callId);
      if (!mounted) return;
      setState(() => _state = next);
      if (!next.isPending) timer.cancel();
    });
  }

  bool get _isHuman => widget.kind == 'human';

  IconData get _icon {
    final state = _state;
    if (state == null || state.isPending) return Icons.phone_in_talk_rounded;
    if (state.isSuccess) return Icons.check_circle_rounded;
    return Icons.error_outline_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final pending = state == null || state.isPending;
    final title = _isHuman ? 'Human Support' : 'OXRO AI Voice Support';
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          key: const ValueKey('voice_call_back'),
          icon: const Icon(Icons.arrow_back, color: OxroColors.charcoal),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: context.font(16),
            fontWeight: FontWeight.w800,
            color: OxroColors.charcoal,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            context.padX,
            context.rs(16),
            context.padX,
            24,
          ),
          children: [
            Container(
              padding: EdgeInsets.all(context.rs(18)),
              decoration: BoxDecoration(
                color: OxroColors.premiumCream,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: OxroColors.premiumChampagne),
              ),
              child: Column(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: pending
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(
                              color: OxroColors.primary,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Icon(
                            _icon,
                            size: 32,
                            color: state.isSuccess
                                ? OxroColors.green
                                : OxroColors.red,
                          ),
                  ),
                  SizedBox(height: context.rs(14)),
                  Text(
                    _isHuman
                        ? 'Requesting a human executive'
                        : 'Connecting to our AI assistant',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: context.font(17),
                      fontWeight: FontWeight.w800,
                      color: OxroColors.charcoal,
                    ),
                  ),
                  SizedBox(height: context.rs(8)),
                  Text(
                    state?.message ?? 'Starting your request…',
                    key: const ValueKey('voice_call_status'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: context.font(13),
                      color: OxroColors.premiumInk,
                      height: 1.4,
                    ),
                  ),
                  if (_isHuman && state != null && state.isSuccess) ...[
                    SizedBox(height: context.rs(10)),
                    const Text(
                      'A priority request has been raised. Our support team will contact you on your registered number.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: OxroColors.premiumMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: context.rs(18)),
            if (state != null && !pending && !state.isSuccess)
              SizedBox(
                width: double.infinity,
                height: context.btnH,
                child: OutlinedButton.icon(
                  key: const ValueKey('voice_call_retry'),
                  onPressed: _start,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: OxroColors.buttonBlue,
                    side: const BorderSide(color: OxroColors.buttonBlue),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            if (state != null && !pending)
              SizedBox(
                width: double.infinity,
                height: context.btnH,
                child: TextButton(
                  key: const ValueKey('voice_call_done'),
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Done'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
