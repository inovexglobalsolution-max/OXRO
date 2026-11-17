import 'dart:io';

import 'package:flutter/foundation.dart';

bool get isAndroidPlatform =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

String? readEnvironment(String key) {
  if (kIsWeb) return null;
  try {
    return Platform.environment[key];
  } catch (_) {
    return null;
  }
}

bool isSocketException(Object e) => e is SocketException;
