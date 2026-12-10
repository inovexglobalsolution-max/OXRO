import 'package:flutter/material.dart';

import 'package:oxro/app/widgets/payment_brand_icons.dart';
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
    id: 'card',
    label: 'Credit / Debit Card',
    sub: 'Enter card details securely via Razorpay',
    asset: 'assets/images/payment_methods/credit_card.png',
  ),
  (
    id: 'razorpay',
    label: 'NetBanking / Other UPI',
    sub: 'Secure checkout via Razorpay',
    asset: 'assets/images/payment_methods/upi.png',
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
    backgroundColor: const Color(0xFFF7F9FC),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            SizedBox(height: context.rs(12)),
            Text(
              title,
              style: TextStyle(
                fontSize: context.font(15),
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F172A),
              ),
            ),
            SizedBox(height: 2),
            Text(
              amount,
              style: TextStyle(
                fontSize: context.font(12.5),
                fontWeight: FontWeight.w700,
                color: const Color(0xFF64748B),
              ),
            ),
            SizedBox(height: context.rs(10)),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final route in _routes)
                      Padding(
                        key: ValueKey('payment_route_${route.id}'),
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => Navigator.of(context).pop(route.id),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  _RouteIcon(asset: route.asset),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          route.label,
                                          style: TextStyle(
                                            fontSize: context.font(13.5),
                                            fontWeight: FontWeight.w800,
                                            color: const Color(0xFF0F172A),
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          route.sub,
                                          style: TextStyle(
                                            fontSize: context.font(11),
                                            color: const Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                    color: Color(0xFF0131F3),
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
  Widget build(BuildContext context) =>
      PaymentBrandIcon.forAsset(asset, key: ValueKey('route_icon_$asset'));
}
