import 'package:flutter/material.dart';

import 'package:oxro/features/orders/presentation/widgets/invoice_view.dart';

class OrderDetailsScreen extends StatelessWidget {
  const OrderDetailsScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('details_screen'),
      backgroundColor: Colors.white,
      body: InvoiceView(orderId: orderId, showRating: true),
    );
  }
}
