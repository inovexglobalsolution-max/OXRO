import 'dart:io';

import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Which installed UPI app a tile maps to (Android package name).
const Map<String, String> kUpiAppPackages = {
  'gpay': 'com.google.android.apps.nbu.paisa.user',
  'phonepe': 'com.phonepe.app',
  'paytm': 'net.one97.paytm',
  'whatsapp': 'com.whatsapp',
};

/// Builds the standard `upi://pay` URI (amount in rupees, 2dp).
Uri buildUpiPayUri({
  required String merchantVpa,
  required String merchantName,
  required int amountPaise,
  required String transactionRef,
  required String transactionNote,
}) {
  final amount = (amountPaise / 100).toStringAsFixed(2);
  return Uri(
    scheme: 'upi',
    host: 'pay',
    queryParameters: {
      'pa': merchantVpa,
      'pn': merchantName,
      'am': amount,
      'cu': 'INR',
      'tr': transactionRef,
      'tn': transactionNote,
    },
  );
}

/// Launches a UPI app with a prefilled pay request.
///
/// Order of attempts:
/// 1. Package-targeted Android intent when [upiApp] is a known app
///    (one-tap straight into that app).
/// 2. Generic `upi://pay` external launch (system chooser).
///
/// Returns true when the intent was accepted by the platform. Fire-and-
/// forget — Android gives no reliable payment-result payload, so callers
/// must not treat this as proof of payment.
Future<bool> launchUpiIntent(Uri uri, {String? upiApp}) async {
  if (!Platform.isAndroid) return false;

  final package = upiApp == null ? null : kUpiAppPackages[upiApp];
  if (package != null) {
    try {
      final intent = AndroidIntent(
        action: 'android.intent.action.VIEW',
        data: uri.toString(),
        package: package,
      );
      if (await intent.canResolveActivity() == true) {
        await intent.launch();
        return true;
      }
      return await _launchGeneric(uri);
    } on PlatformException catch (_) {
      return _launchGeneric(uri);
    }
  }
  return _launchGeneric(uri);
}

Future<bool> _launchGeneric(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
