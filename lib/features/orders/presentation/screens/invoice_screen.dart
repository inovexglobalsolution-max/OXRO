import 'package:flutter/material.dart';

import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/features/orders/presentation/widgets/invoice_view.dart';

class InvoiceScreen extends StatelessWidget {
  const InvoiceScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Invoice',
          style: TextStyle(
            color: OxroColors.charcoal,
            fontWeight: FontWeight.w800,
          ),
        ),
        iconTheme: const IconThemeData(color: OxroColors.charcoal),
      ),
      body: InvoiceView(orderId: orderId),
    );
  }
}
