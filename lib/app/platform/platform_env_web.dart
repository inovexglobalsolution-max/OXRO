import 'package:flutter/foundation.dart';

bool get isAndroidPlatform =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

String? readEnvironment(String key) => null;

bool isSocketException(Object e) => false;
