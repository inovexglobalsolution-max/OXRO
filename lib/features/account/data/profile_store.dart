import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/app/repositories/profile_repo.dart';

/// Logged-in profile persisted on device (Supabase auth replaces later).
class ProfileStore extends ChangeNotifier {
  ProfileStore._();

  /// Global instance (tests drive via [resetForTests] + [load]).
  static final ProfileStore instance = ProfileStore._();

  static const _kName = 'oxro_name';
  static const _kEmail = 'oxro_email';
  static const _kPhone = 'oxro_phone';
  static const _kSeenOnboarding = 'oxro_seen_onboarding';
  static const _kWelcomeShown = 'oxro_welcome_shown';
  static const _kAvatar = 'oxro_avatar';

  /// Picked photos are downscaled before storage; this cap protects
  /// SharedPreferences from accidentally holding a full-resolution image.
  static const maxAvatarBytes = 2 * 1024 * 1024;

  @visibleForTesting
  static void resetForTests() {
    instance._name = null;
    instance._email = null;
    instance._phone = null;
    instance._avatarBytes = null;
    instance._seenOnboarding = false;
    instance._welcomeShown = false;
    instance._loaded = false;
    instance._lastRemoteSyncResult = null;
    instance.notifyListeners();
  }

  bool? _lastRemoteSyncResult;

  /// True when the last profile write reached the backend; false when it
  /// could not. Null before any network-backed sync attempt.
  bool? get lastRemoteSyncResult => _lastRemoteSyncResult;

  String? _name;
  String? _email;
  String? _phone;
  Uint8List? _avatarBytes;
  bool _seenOnboarding = false;
  bool _loaded = false;
  bool _welcomeShown = false;

  Future<void>? _refreshInFlight;

  String? get name => _name;
  String? get email => _email;
  String? get phone => _phone;
  Uint8List? get avatarBytes => _avatarBytes;
  bool get hasAvatar => _avatarBytes != null && _avatarBytes!.isNotEmpty;
  bool get seenOnboarding => _seenOnboarding;
  bool get loaded => _loaded;
  bool get welcomeShown => _welcomeShown;

  /// Logged in via email OTP or phone OTP (either identity counts).
  bool get isLoggedIn =>
      (_email != null && _email!.isNotEmpty) ||
      (_phone != null && _phone!.isNotEmpty);

  /// Indian 10-digit mobile ([6-9] start). Empty = not set (allowed).
  static String? validatePhone(String v) {
    final t = v.trim();
    if (t.isEmpty) return null;
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(t)) {
      return 'Enter valid 10-digit mobile';
    }
    return null;
  }

  static String? validateName(String v) {
    final t = v.trim();
    if (!RegExp(r'^[A-Za-z][A-Za-z ]{2,}$').hasMatch(t)) {
      return 'Enter a valid name (min 3 letters)';
    }
    return null;
  }

  String get displayName {
    final n = _name?.trim();
    if (n != null && n.isNotEmpty) return n;
    final e = _email?.trim() ?? '';
    final at = e.indexOf('@');
    if (at > 0) return e.substring(0, at);
    return 'Guest User';
  }

  /// Loads persisted profile (call once at splash).
  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _name = p.getString(_kName);
    _email = p.getString(_kEmail);
    _phone = p.getString(_kPhone);
    _seenOnboarding = p.getBool(_kSeenOnboarding) ?? false;
    _welcomeShown = p.getBool(_kWelcomeShown) ?? false;
    _avatarBytes = _decodeAvatar(p.getString(_kAvatar));
    _loaded = true;
    notifyListeners();
    if (!CustomerIdentity.networkEnabled) return;
    // Fire-and-forget so a slow/unreachable backend never blocks the splash
    // (the local profile stays authoritative offline).
    unawaited(() async {
      try {
        final remote = await ProfileRepo().fetchProfile();
        final remoteEmpty =
            remote == null ||
            (((remote['name'] as String?) ?? '').trim().isEmpty &&
                ((remote['email'] as String?) ?? '').trim().isEmpty &&
                ((remote['phone'] as String?) ?? '').trim().isEmpty);
        if (remoteEmpty) {
          // Server has no profile yet — push the local snapshot so details
          // saved offline land in the DB instead of staying device-only.
          final hasLocal =
              ((_name ?? '').trim().isNotEmpty) ||
              ((_email ?? '').trim().isNotEmpty) ||
              ((_phone ?? '').trim().isNotEmpty);
          if (hasLocal) {
            await _pushProfile({
              'name': _name,
              'email': _email,
              'phone': _phone,
            });
          }
          return;
        }
        final n = remote['name'];
        final e = remote['email'];
        final ph = remote['phone'];
        var changed = false;
        if (n is String && n.trim().isNotEmpty) {
          final next = n.trim();
          if (_name != next) {
            _name = next;
            await p.setString(_kName, next);
            changed = true;
          }
        }
        if (e is String && e.trim().isNotEmpty) {
          final next = e.trim();
          if (_email != next) {
            _email = next;
            await p.setString(_kEmail, next);
            changed = true;
          }
        }
        if (ph is String && ph.trim().isNotEmpty) {
          final next = ph.trim();
          if (_phone != next) {
            _phone = next;
            await p.setString(_kPhone, next);
            changed = true;
          }
        }
        if (changed) notifyListeners();
      } catch (_) {
        // Offline — the local profile stays authoritative.
      }
    }());
  }

  /// Pull-to-refresh: fetches the remote profile and merges only
  /// non-empty fields into the current profile. Never reads prefs
  /// over unsaved edits, never pushes on refresh, and never touches
  /// onboarding/welcome/avatar/auth state.
  Future<void> refresh() {
    final inflight = _refreshInFlight;
    if (inflight != null) return inflight;
    if (!CustomerIdentity.networkEnabled) return Future<void>.value();
    final future = _refreshRemote();
    _refreshInFlight = future;
    return future.whenComplete(() {
      if (identical(_refreshInFlight, future)) _refreshInFlight = null;
    });
  }

  Future<void> _refreshRemote() async {
    try {
      final remote = await ProfileRepo().fetchProfile();
      if (remote == null) return;
      final remoteEmpty =
          (((remote['name'] as String?) ?? '').trim().isEmpty &&
          ((remote['email'] as String?) ?? '').trim().isEmpty &&
          ((remote['phone'] as String?) ?? '').trim().isEmpty);
      if (remoteEmpty) return;
      final p = await SharedPreferences.getInstance();
      var changed = false;
      final n = remote['name'];
      final e = remote['email'];
      final ph = remote['phone'];
      if (n is String && n.trim().isNotEmpty && _name != n.trim()) {
        _name = n.trim();
        await p.setString(_kName, _name!);
        changed = true;
      }
      if (e is String && e.trim().isNotEmpty && _email != e.trim()) {
        _email = e.trim();
        await p.setString(_kEmail, _email!);
        changed = true;
      }
      if (ph is String && ph.trim().isNotEmpty && _phone != ph.trim()) {
        _phone = ph.trim();
        await p.setString(_kPhone, _phone!);
        changed = true;
      }
      if (changed) notifyListeners();
    } catch (_) {
      // Offline — keep the profile already on screen.
    }
  }

  static Future<bool> _pushProfile(Map<String, dynamic> data) async {
    if (!CustomerIdentity.networkEnabled) return true;
    try {
      return await ProfileRepo().updateProfile(data);
    } catch (_) {
      // Best-effort sync only; caller decides whether to surface the result.
      return false;
    }
  }

  /// Retries the current local profile snapshot against the backend.
  Future<bool> retryProfileSync() async {
    final ok = await _pushProfile({
      'name': _name,
      'email': _email,
      'phone': _phone,
    });
    _lastRemoteSyncResult = ok;
    return ok;
  }

  static Uint8List? _decodeAvatar(String? encoded) {
    if (encoded == null || encoded.isEmpty) return null;
    try {
      final bytes = base64Decode(encoded);
      return bytes.isEmpty ? null : bytes;
    } on FormatException {
      return null;
    }
  }

  /// Saves a picked profile photo. Returns an error message or null.
  Future<String?> setAvatar(Uint8List bytes) async {
    if (bytes.isEmpty) return 'Could not read that photo';
    if (bytes.length > maxAvatarBytes) {
      return 'Photo is too large (max 2 MB)';
    }
    final p = await SharedPreferences.getInstance();
    _avatarBytes = bytes;
    await p.setString(_kAvatar, base64Encode(bytes));
    notifyListeners();
    return null;
  }

  /// Removes the profile photo (falls back to the initial/icon avatar).
  Future<void> clearAvatar() async {
    if (_avatarBytes == null) return;
    final p = await SharedPreferences.getInstance();
    _avatarBytes = null;
    await p.remove(_kAvatar);
    notifyListeners();
  }

  /// Marks the welcome popup as shown (saves persistence).
  /// Flag flips before the async write so a Home rebuild cannot
  /// queue a second popup while prefs are loading.
  Future<void> markWelcomeShown() async {
    if (_welcomeShown) return;
    _welcomeShown = true;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kWelcomeShown, true);
    notifyListeners();
  }

  /// Saves login (called after OTP verify).
  /// Email and phone are independent identities — pass whichever
  /// the OTP was sent to (never store a phone number in the email
  /// field). Empty values clear that identity.
  Future<void> save({String? email, String? name, String? phone}) async {
    final p = await SharedPreferences.getInstance();
    if (email != null) {
      final e = email.trim();
      _email = e.isEmpty ? null : e;
    }
    if (name != null) _name = name.trim();
    if (phone != null) {
      final t = phone.trim();
      _phone = t.isEmpty ? null : t;
    }
    if (_email == null) {
      await p.remove(_kEmail);
    } else {
      await p.setString(_kEmail, _email!);
    }
    if (_name != null) await p.setString(_kName, _name!);
    if (_phone == null) {
      await p.remove(_kPhone);
    } else {
      await p.setString(_kPhone, _phone!);
    }
    notifyListeners();
    unawaited(_pushProfile({'name': _name, 'email': _email, 'phone': _phone}));
  }

  /// Updates display name (edit profile).
  Future<bool> updateName(String name) async {
    if (validateName(name) != null) return false;
    final p = await SharedPreferences.getInstance();
    _name = name.trim();
    await p.setString(_kName, _name!);
    notifyListeners();
    unawaited(_pushProfile({'name': _name, 'email': _email, 'phone': _phone}));
    return true;
  }

  /// Updates phone (edit profile). Empty clears it.
  Future<bool> updatePhone(String phone) async {
    if (validatePhone(phone) != null) return false;
    final p = await SharedPreferences.getInstance();
    final t = phone.trim();
    _phone = t.isEmpty ? null : t;
    if (_phone == null) {
      await p.remove(_kPhone);
    } else {
      await p.setString(_kPhone, _phone!);
    }
    notifyListeners();
    unawaited(_pushProfile({'name': _name, 'email': _email, 'phone': _phone}));
    return true;
  }

  /// Updates name + phone together (edit screen save).
  /// Returns error string or null on success.
  Future<String?> updateProfile({
    required String name,
    required String phone,
  }) async {
    final nameErr = validateName(name);
    if (nameErr != null) return nameErr;
    final phoneErr = validatePhone(phone);
    if (phoneErr != null) return phoneErr;
    final p = await SharedPreferences.getInstance();
    _name = name.trim();
    final t = phone.trim();
    _phone = t.isEmpty ? null : t;
    await p.setString(_kName, _name!);
    if (_phone == null) {
      await p.remove(_kPhone);
    } else {
      await p.setString(_kPhone, _phone!);
    }
    notifyListeners();
    _lastRemoteSyncResult = await _pushProfile({
      'name': _name,
      'email': _email,
      'phone': _phone,
    });
    return null;
  }

  Future<void> markOnboardingSeen() async {
    final p = await SharedPreferences.getInstance();
    _seenOnboarding = true;
    await p.setBool(_kSeenOnboarding, true);
    notifyListeners();
  }

  /// Logs out (keeps onboarding flag so flow is not repeated).
  Future<void> logout() async {
    final p = await SharedPreferences.getInstance();
    _name = null;
    _email = null;
    _phone = null;
    _avatarBytes = null;
    await p.remove(_kName);
    await p.remove(_kEmail);
    await p.remove(_kPhone);
    await p.remove(_kAvatar);
    notifyListeners();
  }
}
