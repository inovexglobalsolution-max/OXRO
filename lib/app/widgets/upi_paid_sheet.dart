import 'package:flutter/material.dart';

import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';

const _upiAppNames = {
  'gpay': 'Google Pay',
  'phonepe': 'PhonePe',
  'paytm': 'Paytm',
  'whatsapp': 'WhatsApp Pay',
  'any': 'your UPI app',
};

/// Confirmation sheet shown after the bill is handed to a UPI app.
///
/// Android gives no reliable payment-result payload, so the app cannot
/// verify a direct UPI intent. The order stays hidden until the customer
/// confirms in this sheet (or backs out, keeping the bag).
///
/// Returns the UTR/reference string (possibly empty when the customer
/// didn't enter one) when confirmed, or null when cancelled.
Future<String?> showUpiPaidSheet(
  BuildContext context, {
  required int amountPaise,
  String? upiApp,
}) {
  return showModalBottomSheet<String?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _UpiPaidSheet(amountPaise: amountPaise, upiApp: upiApp),
  );
}

class _UpiPaidSheet extends StatefulWidget {
  const _UpiPaidSheet({required this.amountPaise, this.upiApp});

  final int amountPaise;
  final String? upiApp;

  @override
  State<_UpiPaidSheet> createState() => _UpiPaidSheetState();
}

class _UpiPaidSheetState extends State<_UpiPaidSheet> {
  final _utrCtrl = TextEditingController();

  @override
  void dispose() {
    _utrCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appName = _upiAppNames[widget.upiApp] ?? 'your UPI app';
    final amount = '₹${(widget.amountPaise / 100).toStringAsFixed(2)}';
    return SafeArea(
      key: const ValueKey('upi_paid_sheet'),
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            context.padX,
            6,
            context.padX,
            context.rs(16) + 8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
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
              SizedBox(height: context.rs(14)),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: OxroColors.orangeBottom.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: OxroColors.orangeDark,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Complete payment',
                          style: TextStyle(
                            fontSize: context.font(16),
                            fontWeight: FontWeight.w800,
                            color: OxroColors.charcoal,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          '$appName · $amount',
                          style: TextStyle(
                            fontSize: context.font(12),
                            color: OxroColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: context.rs(12)),
              Text(
                "A payment request of $amount was sent to $appName. "
                "The order is confirmed once you approve it there and tap "
                "I've paid.",
                style: TextStyle(
                  fontSize: context.font(12.5),
                  height: 1.45,
                  color: OxroColors.muted,
                ),
              ),
              SizedBox(height: context.rs(12)),
              TextField(
                key: const ValueKey('upi_utr'),
                controller: _utrCtrl,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: 'UTR / reference number (optional)',
                  hintStyle: const TextStyle(fontSize: 13),
                  filled: true,
                  fillColor: OxroColors.pageBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
              SizedBox(height: context.rs(12)),
              FilledButton(
                key: const ValueKey('upi_paid_confirm'),
                style: FilledButton.styleFrom(
                  backgroundColor: OxroColors.buttonBlue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () =>
                    Navigator.of(context).pop(_utrCtrl.text.trim()),
                child: const Text(
                  "I've paid",
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
              SizedBox(height: context.rs(6)),
              TextButton(
                key: const ValueKey('upi_paid_cancel'),
                onPressed: () => Navigator.of(context).pop(null),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: OxroColors.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
