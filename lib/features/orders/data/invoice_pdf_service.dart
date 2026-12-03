import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'package:oxro/features/orders/data/order_store.dart';

class InvoicePdfService {
  static bool debugForceFailure = false;

  static Future<File> _buildFile(String orderId) async {
    if (debugForceFailure) throw Exception('forced');
    final order = OrderStore.instance.all.firstWhere(
      (o) => o.id == orderId,
      orElse: () => throw Exception('order not found'),
    );
    final bill = order.bill;
    final products = order.products;
    final addr = order.deliveryAddressSnapshot;

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Text(
            'OXRO',
            style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.orange,
            ),
          ),
          pw.Text(
            'Food Delivery Invoice',
            style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Order ID: $orderId'),
          pw.Text('Kitchen: ${order.kitchenName ?? '-'}'),
          if (order.instructions != null)
            pw.Text('Note: ${order.instructions}'),
          if (order.cutleryOptIn != null)
            pw.Text(
              'Cutlery: ${order.cutleryOptIn! ? 'Opted in' : 'Not requested'}',
            ),
          pw.Text('Date: ${order.date}'),
          pw.Text(
            'Payment: ${order.paymentMethod ?? order.paymentStatus ?? 'Prepaid / Pay on delivery'}',
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            'DELIVERED TO',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            addr != null
                ? '${addr['name'] ?? ''} - ${addr['phone'] ?? ''}\n${addr['line'] ?? ''}, ${addr['city'] ?? ''} - ${addr['pin'] ?? ''}'
                : 'No address on file',
          ),
          pw.SizedBox(height: 10),
          pw.Text('ITEMS', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.TableHelper.fromTextArray(
            headers: ['Item', 'Qty', 'Price', 'Total'],
            data: [
              for (final p in products)
                [p.name, '1', 'Rs ${p.price}', 'Rs ${p.price}'],
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            'PAYMENT SUMMARY',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          if (order.billSummary != null) ...[
            _pdfRow(
              'Item total',
              'Rs ${(order.billSummary!.itemTotalPaise / 100).toStringAsFixed(2)}',
            ),
            if (order.billSummary!.totalGstPaise > 0)
              _pdfRow(
                'GST (govt. taxes)',
                'Rs ${(order.billSummary!.totalGstPaise / 100).toStringAsFixed(2)}',
              ),
            _pdfRow(
              'Delivery partner fee',
              'Rs ${(order.billSummary!.deliveryPartnerFeePaise / 100).toStringAsFixed(2)}',
            ),
            _pdfRow(
              'Platform fee',
              'Rs ${(order.billSummary!.platformFeePaise / 100).toStringAsFixed(2)}',
            ),
            if (order.billSummary!.hasPayOnDelivery)
              _pdfRow(
                'Pay on delivery fee',
                'Rs ${(order.billSummary!.payOnDeliveryFeePaise / 100).toStringAsFixed(2)}',
              ),
            _pdfRow(
              'Grand Total',
              'Rs ${(order.billSummary!.grandTotalPaise / 100).toStringAsFixed(2)}',
              bold: true,
            ),
            if (order.billSummary!.cashRoundOffPaise > 0)
              _pdfRow(
                'Cash Round Off',
                'Rs ${(order.billSummary!.cashRoundOffPaise / 100).toStringAsFixed(2)}',
              ),
            _pdfRow(
              'To pay',
              'Rs ${(order.billSummary!.finalAmountPayablePaise / 100).toStringAsFixed(2)}',
              bold: true,
            ),
          ] else if (bill != null) ...[
            _pdfRow('Item total', 'Rs ${bill.itemSubtotalPaise ~/ 100}'),
            if (bill.packagingPaise > 0)
              _pdfRow('Packaging', 'Rs ${bill.packagingPaise ~/ 100}'),
            _pdfRow(
              'Delivery fee',
              bill.deliveryPaise == 0
                  ? 'FREE'
                  : 'Rs ${bill.deliveryPaise ~/ 100}',
            ),
            if (bill.smallCartFeePaise > 0)
              _pdfRow('Small cart fee', 'Rs ${bill.smallCartFeePaise ~/ 100}'),
            _pdfRow(
              'Platform fee',
              bill.platformFeePaise == 0
                  ? 'FREE'
                  : 'Rs ${bill.platformFeePaise ~/ 100}',
            ),
            if (bill.tipPaise > 0) _pdfRow('Tip', 'Rs ${bill.tipPaise ~/ 100}'),
            if (bill.donationPaise > 0)
              _pdfRow('Donation', 'Rs ${bill.donationPaise ~/ 100}'),
            if (bill.discountPaise > 0)
              _pdfRow('Discount', '-Rs ${bill.discountPaise ~/ 100}'),
          ] else
            _pdfRow(
              'Items Total',
              'Rs ${products.fold<int>(0, (s, p) => s + p.price)}',
            ),
          pw.Divider(),
          _pdfRow('Grand Total', 'Rs ${order.payablePaise ~/ 100}', bold: true),
          pw.SizedBox(height: 8),
          pw.Text(
            'Prices are frozen at order time.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey),
          ),
        ],
      ),
    );
    final bytes = await doc.save();
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/OXRO-Invoice-$orderId.pdf');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static pw.Widget _pdfRow(String label, String value, {bool bold = false}) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    );
  }

  static Future<File> saveInvoice(String orderId) => _buildFile(orderId);

  static Future<void> shareInvoice(String orderId) async {
    final file = await _buildFile(orderId);
    final box =
        WidgetsBinding.instance.platformDispatcher.views.first.physicalSize;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        subject: 'OXRO Invoice $orderId',
        sharePositionOrigin: Rect.fromLTWH(0, 0, box.width, box.height),
      ),
    );
  }

  /// Test helper: expose bytes for assertions.
  static Future<List<int>> buildBytes(String orderId) async {
    // Rebuild without writing file for tests.
    final order = OrderStore.instance.all.firstWhere((o) => o.id == orderId);
    final bill = order.bill;
    final products = order.products;
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        build: (ctx) => pw.Text(
          'OXRO Invoice $orderId - ${products.length} items - ${bill?.grandTotalPaise ?? 0}',
        ),
      ),
    );
    return doc.save();
  }
}
