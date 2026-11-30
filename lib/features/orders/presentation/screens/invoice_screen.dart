import 'package:flutter/material.dart';

import 'package:oxro/features/orders/presentation/widgets/invoice_view.dart';

class InvoiceScreen extends StatelessWidget {
  const InvoiceScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: InvoiceView(orderId: orderId, scrollAsList: true),
    );
  }
}
