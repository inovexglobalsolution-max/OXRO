import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'package:oxro/app/api/api_client.dart';
import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/app/security/token_manager.dart';

class AuthRepo {
  final ApiClient _client = ApiClient();

  /// Returns null on success, or a user-facing error message on failure.
  Future<String?> sendOtp(String email) async {
    if (!CustomerIdentity.networkEnabled) return null;
    try {
      final res = await _client.post(
        '/auth/send-otp',
        body: {'email': email.trim()},
      );
      if (res.statusCode == 200) return null;
      return _errorFrom(res, 'Could not send OTP — try again');
    } on TimeoutException {
      return 'Server is taking too long — try again';
    } catch (_) {
      return 'Could not reach server — check connection';
    }
  }

  /// Returns null on success, or a user-facing error message on failure.
  Future<String?> verifyOtp({
    required String email,
    required String token,
    String? name,
  }) async {
    if (!CustomerIdentity.networkEnabled) return null;
    try {
      final res = await _client.post(
        '/auth/verify-otp',
        body: {
          'email': email.trim(),
          'token': token.trim(),
          if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        },
      );
      if (res.statusCode == 200) {
        await _saveTokens(res.body);
        return null;
      }
      return _errorFrom(res, 'Invalid or expired code');
    } on TimeoutException {
      return 'Server is taking too long — try again';
    } catch (_) {
      return 'Could not reach server — check connection';
    }
  }

  static const _googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );
  static String get _resolvedGoogleServerClientId =>
      _googleServerClientId.trim();
  bool _googleReady = false;

  /// Interactive Google sign-in. Returns `(error, email, name)` — exactly one
  /// of error/email is non-null.
  Future<(String?, String?, String?)> googleSignIn() async {
    if (!CustomerIdentity.networkEnabled) {
      return (null, 'test@example.com', 'Test User');
    }
    final serverClientId = _resolvedGoogleServerClientId;
    if (serverClientId.isEmpty) {
      return (
        'Google sign-in is not configured. Run with --dart-define-from-file=env/dev.json (GOOGLE_SERVER_CLIENT_ID).',
        null,
        null,
      );
    }
    try {
      if (!_googleReady) {
        await GoogleSignIn.instance.initialize(serverClientId: serverClientId);
        _googleReady = true;
      }
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        return (
          'Google account selected, but no ID token was returned. Check the Web OAuth client ID and rebuild the app.',
          null,
          null,
        );
      }
      final res = await _client.post(
        '/auth/google',
        body: {'idToken': idToken},
      );
      if (res.statusCode != 200) {
        return (_errorFrom(res, 'Google sign-in failed'), null, null);
      }
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      await _saveTokens(res.body);
      final email = decoded['email'] as String?;
      final name = decoded['name'] as String?;
      return (null, email, name);
    } on GoogleSignInException catch (e) {
      final detail = e.description?.trim();
      debugPrint(
        'GoogleSignInException code=${e.code.name} description=${detail ?? ''}',
      );
      switch (e.code) {
        case GoogleSignInExceptionCode.canceled:
          debugPrint(
            'Google sign-in canceled. If an account was selected, verify Android OAuth SHA-1/SHA-256 for package com.example.oxro and the Web client ID.',
          );
          return (
            'Google sign-in was cancelled. Please try again.',
            null,
            null,
          );
        case GoogleSignInExceptionCode.interrupted:
          return (
            'Google sign-in was interrupted. Please try again.',
            null,
            null,
          );
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          return (
            'Google sign-in configuration error. Check Android OAuth SHA/package and GOOGLE_SERVER_CLIENT_ID.',
            null,
            null,
          );
        case GoogleSignInExceptionCode.uiUnavailable:
          return (
            'Google sign-in could not open. Please try again from an active screen.',
            null,
            null,
          );
        case GoogleSignInExceptionCode.userMismatch:
          return ('Google account mismatch. Please try again.', null, null);
        case GoogleSignInExceptionCode.unknownError:
          return (
            detail != null && detail.isNotEmpty
                ? 'Google sign-in failed: $detail'
                : 'Google sign-in failed. Please try again.',
            null,
            null,
          );
      }
    } on PlatformException catch (e) {
      debugPrint(
        'GoogleSignIn PlatformException code=${e.code} message=${e.message ?? ''}',
      );
      final msg = (e.message ?? '').trim();
      return (
        msg.isNotEmpty
            ? 'Google sign-in failed: $msg'
            : 'Google sign-in failed (${e.code}).',
        null,
        null,
      );
    } on TimeoutException {
      return ('Server is taking too long - try again', null, null);
    } catch (e) {
      debugPrint('Google sign-in unexpected error: $e');
      return ('Google sign-in failed. Please try again.', null, null);
    }
  }

  Future<void> _saveTokens(String body) async {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return;
      final access = decoded['accessToken'] as String?;
      final refresh = decoded['refreshToken'] as String?;
      if ((access ?? '').isNotEmpty || (refresh ?? '').isNotEmpty) {
        await TokenManager().saveTokens(access: access, refresh: refresh);
      }
    } catch (_) {}
  }

  String _errorFrom(http.Response res, String fallback) {
    if (res.statusCode >= 500) return fallback;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['error'] is String) {
        final msg = (decoded['error'] as String).trim();
        if (msg.isNotEmpty) return msg;
      }
    } catch (_) {}
    return fallback;
  }
}
