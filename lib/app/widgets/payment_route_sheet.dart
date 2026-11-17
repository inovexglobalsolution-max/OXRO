import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';

const _routes = <({String id, String label, String sub, String? asset})>[
  (
    id: 'gpay',
    label: 'Google Pay',
    sub: 'Pay directly in the Google Pay app',
    asset: 'assets/images/payment_methods/google_pay_official.svg',
  ),
  (
    id: 'phonepe',
    label: 'PhonePe',
    sub: 'Pay directly in the PhonePe app',
    asset: 'assets/images/payment_methods/phonepe_official.svg',
  ),
  (
    id: 'paytm',
    label: 'Paytm',
    sub: 'Pay directly in the Paytm app',
    asset: 'assets/images/payment_methods/paytm_official.png',
  ),
  (
    id: 'whatsapp',
    label: 'WhatsApp Pay',
    sub: 'Pay directly in WhatsApp',
    asset: 'assets/images/payment_methods/whatsapp_official.svg',
  ),
  (
    id: 'razorpay',
    label: 'Card / NetBanking / Other UPI',
    sub: 'Secure checkout via Razorpay',
    asset: 'assets/images/payment_methods/credit_card.png',
  ),
];

const _upiPayApps = {'gpay', 'phonepe', 'paytm', 'whatsapp'};

bool isDirectUpiApp(String? route) =>
    route != null && _upiPayApps.contains(route);

/// Picks a payment route for flows that don't carry a checkout-style
/// method selection (wallet top-up, reservation fee). Returns the route
/// id ('gpay' | 'phonepe' | 'paytm' | 'whatsapp' | 'razorpay'), or null
/// when the customer dismisses the sheet.
Future<String?> showPaymentRouteSheet(
  BuildContext context, {
  required int amountPaise,
  required String title,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _PaymentRouteSheet(amountPaise: amountPaise, title: title),
  );
}

class _PaymentRouteSheet extends StatelessWidget {
  const _PaymentRouteSheet({required this.amountPaise, required this.title});

  final int amountPaise;
  final String title;

  @override
  Widget build(BuildContext context) {
    final amount = '₹${(amountPaise / 100).toStringAsFixed(2)}';
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(context.padX, 6, context.padX, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: OxroColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            SizedBox(height: context.rs(12)),
            Text(
              title,
              style: TextStyle(
                fontSize: context.font(15),
                fontWeight: FontWeight.w900,
                color: OxroColors.charcoal,
              ),
            ),
            SizedBox(height: 2),
            Text(
              amount,
              style: TextStyle(
                fontSize: context.font(12.5),
                fontWeight: FontWeight.w700,
                color: OxroColors.muted,
              ),
            ),
            SizedBox(height: context.rs(10)),
            for (final route in _routes)
              Padding(
                key: ValueKey('payment_route_${route.id}'),
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: OxroColors.pageBg,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(context).pop(route.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          _RouteIcon(asset: route.asset),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  route.label,
                                  style: TextStyle(
                                    fontSize: context.font(13.5),
                                    fontWeight: FontWeight.w800,
                                    color: OxroColors.charcoal,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  route.sub,
                                  style: TextStyle(
                                    fontSize: context.font(11),
                                    color: OxroColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: OxroColors.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RouteIcon extends StatelessWidget {
  const _RouteIcon({this.asset});

  final String? asset;

  @override
  Widget build(BuildContext context) {
    const fallback = Icons.account_balance_wallet_outlined;
    final child = asset == null
        ? Icon(fallback, color: OxroColors.orangeDark, size: 26)
        : asset!.endsWith('.svg')
        ? SvgPicture.asset(
            asset!,
            width: 42,
            height: 28,
            fit: BoxFit.contain,
            placeholderBuilder: (_) =>
                Icon(fallback, color: OxroColors.orangeDark, size: 26),
          )
        : Image.asset(
            asset!,
            width: 42,
            height: 28,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) =>
                Icon(fallback, color: OxroColors.orangeDark, size: 26),
          );
    return Container(
      width: 56,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: OxroColors.border),
      ),
      child: child,
    );
  }
}
