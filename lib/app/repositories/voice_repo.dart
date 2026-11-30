import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:oxro/app/api/api_client.dart';
import 'package:oxro/app/api/auth_interceptor.dart';
import 'package:oxro/app/api/customer_identity.dart';

enum VoiceStatus {
  initiating,
  calling,
  completed,
  failed,
  callbackRequired,
  escalated,
  notConfigured,
  authRequired,
  error,
}

class VoiceCallState {
  const VoiceCallState(
    this.status,
    this.message, {
    this.callId,
    this.attemptId,
  });

  final VoiceStatus status;
  final String message;
  final String? callId;
  final String? attemptId;

  bool get isPending =>
      status == VoiceStatus.initiating || status == VoiceStatus.calling;

  bool get isSuccess =>
      status == VoiceStatus.completed ||
      status == VoiceStatus.callbackRequired ||
      status == VoiceStatus.escalated;
}

class VoiceRepo {
  final ApiClient _client = ApiClient();
  final AuthInterceptor _auth = AuthInterceptor();

  @visibleForTesting
  static VoiceCallState? debugCallResult;

  @visibleForTesting
  static Map<String, VoiceCallState> debugStatuses = const {};

  static bool debugSkipPolling = false;

  @visibleForTesting
  static void resetForTests() {
    debugCallResult = null;
    debugStatuses = const {};
    debugSkipPolling = false;
  }

  Future<Map<String, String>> _headers() => _auth.injectHeaders(null);

  Future<VoiceCallState> call({
    required String kind,
    String? orderId,
    String? ticketId,
  }) async {
    final forced = debugCallResult;
    if (forced != null) return forced;
    if (!CustomerIdentity.networkEnabled) {
      return const VoiceCallState(
        VoiceStatus.notConfigured,
        'Voice support needs sign-in and backend setup',
      );
    }
    try {
      final res = await _client.post(
        '/voice/call',
        headers: await _headers(),
        body: {
          'kind': kind,
          if (orderId != null && orderId.isNotEmpty) 'orderId': orderId,
          if (ticketId != null && ticketId.isNotEmpty) 'ticketId': ticketId,
        },
      );
      return _parse(res);
    } on TimeoutException {
      return const VoiceCallState(
        VoiceStatus.error,
        'Voice service is taking too long — try again',
      );
    } catch (_) {
      return const VoiceCallState(
        VoiceStatus.error,
        'Could not reach voice support — check connection',
      );
    }
  }

  Future<VoiceCallState> status(String callId) async {
    final forced = debugStatuses[callId];
    if (forced != null) return forced;
    if (!CustomerIdentity.networkEnabled) {
      return const VoiceCallState(
        VoiceStatus.error,
        'Voice status unavailable',
      );
    }
    try {
      final res = await _client.get(
        '/voice/calls/${Uri.encodeComponent(callId)}',
        headers: await _headers(),
      );
      return _parse(res);
    } catch (_) {
      return const VoiceCallState(
        VoiceStatus.error,
        'Could not check call status',
      );
    }
  }

  VoiceCallState _parse(http.Response res) {
    Map<String, dynamic>? decoded;
    try {
      final value = jsonDecode(res.body);
      if (value is Map<String, dynamic>) decoded = value;
    } catch (_) {}

    if (res.statusCode == 200 || res.statusCode == 201) {
      final call = decoded?['call'];
      if (call is Map<String, dynamic>) return _fromCall(call);
      return const VoiceCallState(
        VoiceStatus.error,
        'Could not start the call',
      );
    }

    final code = decoded?['code'] as String? ?? '';
    switch (code) {
      case 'auth_required':
        return const VoiceCallState(
          VoiceStatus.authRequired,
          'Sign in with email OTP to use voice support',
        );
      case 'voice_not_configured':
        return const VoiceCallState(
          VoiceStatus.notConfigured,
          'Voice support is being set up — please try later',
        );
      case 'phone_unavailable':
        return const VoiceCallState(
          VoiceStatus.error,
          'Add your phone number in Account to get a callback',
        );
      case 'duplicate_callback':
        return const VoiceCallState(
          VoiceStatus.calling,
          'A call is already being arranged for you',
        );
      case 'outside_hours':
        return const VoiceCallState(
          VoiceStatus.error,
          'Callbacks are available between 8am and 9pm',
        );
      case 'retry_limit':
        return const VoiceCallState(
          VoiceStatus.error,
          'Callback limit reached — our team will follow up',
        );
      case 'sarvam_busy':
        return const VoiceCallState(
          VoiceStatus.error,
          'Voice service is busy — try again shortly',
        );
      default:
        return const VoiceCallState(
          VoiceStatus.error,
          'Could not start the call — try again',
        );
    }
  }

  VoiceCallState _fromCall(Map<String, dynamic> call) {
    final status = call['status'] as String? ?? '';
    final attemptId = call['attemptId'] as String?;
    final callId = call['id'] as String?;
    switch (status) {
      case 'calling':
      case 'initiating':
        return VoiceCallState(
          VoiceStatus.calling,
          'Calling you shortly — please answer your phone',
          callId: callId,
          attemptId: attemptId,
        );
      case 'completed':
        return VoiceCallState(
          VoiceStatus.completed,
          'Call completed — our team will review the outcome',
          callId: callId,
          attemptId: attemptId,
        );
      case 'callback_required':
        return VoiceCallState(
          VoiceStatus.callbackRequired,
          'We could not reach you — a callback will be attempted again',
          callId: callId,
          attemptId: attemptId,
        );
      case 'escalated':
        return VoiceCallState(
          VoiceStatus.escalated,
          'Your request was passed to a human support executive',
          callId: callId,
          attemptId: attemptId,
        );
      case 'failed':
        return VoiceCallState(
          VoiceStatus.failed,
          'Could not connect the call — please try again',
          callId: callId,
          attemptId: attemptId,
        );
      default:
        return VoiceCallState(
          VoiceStatus.error,
          'Could not start the call — try again',
          callId: callId,
        );
    }
  }
}
