import 'package:flutter/material.dart';

import 'package:oxro/app/widgets/payment_route_sheet.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/app/widgets/upi_paid_sheet.dart';
import 'package:oxro/features/checkout/data/gateway_config.dart';
import 'package:oxro/features/checkout/data/upi_intent.dart';

/// Result of a direct-UPI delivery tip. Payment is never auto-confirmed —
/// Android gives no reliable result, so the UTR stays pending verification.
class TipPaymentResult {
  const TipPaymentResult({
    required this.amountPaise,
    required this.utr,
    required this.status,
  });

  final int amountPaise;
  final String utr;
  final String status;
}

class TipPaymentFlow {
  TipPaymentFlow._();

  @visibleForTesting
  static bool debugForceUpiSuccess = false;

  @visibleForTesting
  static bool debugSkipRouteSheet = false;

  @visibleForTesting
  static String debugTestUtr = 'DEMOUTR123';

  @visibleForTesting
  static Uri? debugLastUpiUri;

  @visibleForTesting
  static void resetForTests() {
    debugForceUpiSuccess = false;
    debugSkipRouteSheet = false;
    debugTestUtr = 'DEMOUTR123';
    debugLastUpiUri = null;
  }

  static Future<TipPaymentResult?> pay(
    BuildContext context, {
    required String orderId,
    required int amountPaise,
  }) async {
    String route = 'any';
    if (!debugSkipRouteSheet) {
      final picked = await showPaymentRouteSheet(
        context,
        amountPaise: amountPaise,
        title: 'Tip your delivery partner',
      );
      if (!context.mounted || picked == null) return null;
      if (picked == 'razorpay') {
        showOxroSnack(context, 'Choose a UPI app to add a tip');
        return null;
      }
      route = picked;
    }

    final config = await GatewayConfigStore.instance.load();
    if (!context.mounted) return null;
    final vpa = config.merchantVpa.trim().isEmpty
        ? '6383737008@hdfc'
        : config.merchantVpa.trim();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final uri = buildUpiPayUri(
      merchantVpa: vpa,
      merchantName: config.merchantName,
      amountPaise: amountPaise,
      transactionRef: 'oxro_tip_${orderId}_$ts',
      transactionNote: 'OXRO delivery tip',
    );
    debugLastUpiUri = uri;

    final launched =
        debugForceUpiSuccess ||
        await launchUpiIntent(uri, upiApp: route == 'any' ? null : route);
    if (!context.mounted) return null;
    if (!launched) {
      showOxroSnack(context, 'Could not open the UPI app');
      return null;
    }

    final utr = debugForceUpiSuccess
        ? debugTestUtr
        : await showUpiPaidSheet(
            context,
            amountPaise: amountPaise,
            upiApp: route,
          );
    if (!context.mounted || utr == null) return null;
    showOxroSnack(context, 'Tip submitted — confirmed after verification');
    return TipPaymentResult(
      amountPaise: amountPaise,
      utr: utr,
      status: 'pending_verification',
    );
  }
}
