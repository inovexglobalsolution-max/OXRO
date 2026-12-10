import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:oxro/features/account/data/profile_store.dart';
import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';

class InvoiceSaveResult {
  const InvoiceSaveResult({
    required this.file,
    required this.fileName,
    this.contentUri,
  });

  final File file;
  final String fileName;
  final String? contentUri;

  String? get openTarget =>
      (contentUri != null && contentUri!.isNotEmpty) ? contentUri : file.path;
}

class InvoicePdfService {
  static const MethodChannel _channel = MethodChannel(
    'com.example.oxro/invoice_pdf',
  );
  static bool debugForceFailure = false;
  static Future<InvoiceSaveResult>? _inFlight;
  static Future<InvoiceSaveResult> Function(String orderId)? debugSaveOverride;

  static Future<InvoiceSaveResult> _saveInternal(String orderId) async {
    if (debugForceFailure) throw Exception('forced');
    if (debugSaveOverride != null) return debugSaveOverride!(orderId);
    final bytes = await buildBytes(orderId);
    final fileName = 'OXRO_Invoice_$orderId.pdf';
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final saved = await _saveAndroid(bytes, fileName);
        if (saved != null) return saved;
      } on PlatformException catch (e) {
        if (e.code == 'permission_denied') rethrow;
      } catch (_) {}
    }
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return InvoiceSaveResult(file: file, fileName: fileName);
  }

  static Future<InvoiceSaveResult?> _saveAndroid(
    Uint8List bytes,
    String fileName,
  ) async {
    Future<Map<dynamic, dynamic>?> invoke() async {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'saveToDownloads',
        {'fileName': fileName, 'bytes': bytes},
      );
      return res;
    }

    try {
      final res = await invoke();
      if (res == null) return null;
      return _resultFromMap(res, fileName, bytes);
    } on PlatformException catch (e) {
      if (e.code != 'permission_denied') rethrow;
      final status = await Permission.storage.request();
      if (!status.isGranted) {
        throw Exception('storage_permission_denied');
      }
      final res = await invoke();
      if (res == null) return null;
      return _resultFromMap(res, fileName, bytes);
    } on MissingPluginException {
      return null;
    }
  }

  static Future<InvoiceSaveResult> _resultFromMap(
    Map<dynamic, dynamic> res,
    String fileName,
    Uint8List bytes,
  ) async {
    final contentUri = (res['uri'] as String?)?.trim();
    final path = (res['path'] as String?)?.trim() ?? '';
    File file;
    if (path.isNotEmpty) {
      file = File(path);
    } else {
      final dir = await getApplicationDocumentsDirectory();
      file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);
    }
    return InvoiceSaveResult(
      file: file,
      fileName: (res['fileName'] as String?)?.trim().isNotEmpty == true
          ? (res['fileName'] as String).trim()
          : fileName,
      contentUri: contentUri?.isNotEmpty == true ? contentUri : null,
    );
  }

  static MockOrder _order(String orderId) {
    final matches = OrderStore.instance.all.where((o) => o.id == orderId);
    if (matches.isEmpty) throw Exception('order not found');
    return matches.first;
  }

  static Future<pw.Document> _buildDocument(MockOrder order) async {
    pw.Font? baseFont;
    try {
      baseFont = pw.Font.ttf(
        await rootBundle.load('assets/fonts/PlusJakartaSans.ttf'),
      );
    } catch (_) {}
    pw.ImageProvider? logo;
    try {
      final data = await rootBundle.load('assets/logo.png');
      logo = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {}
    final doc = pw.Document(
      theme: baseFont == null
          ? null
          : pw.ThemeData.withFont(base: baseFont, bold: baseFont),
    );
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => _invoicePages(order, logo: logo),
      ),
    );
    return doc;
  }

  static List<pw.Widget> _invoicePages(
    MockOrder order, {
    pw.ImageProvider? logo,
  }) {
    final summary = order.billSummary;
    final legacy = order.bill;
    final addr = order.deliveryAddressSnapshot;
    final restaurant = RestaurantRepo.byId(order.restaurantId ?? '');
    final customerName = _customerName(addr);
    final customerPhone = _customerPhone(addr);
    final addressText = _address(addr);
    final placedAt = DateFormat(
      'dd MMM yyyy, hh:mm a',
    ).format(order.placedAtOrNow);

    final itemTotalPaise =
        summary?.itemTotalPaise ??
        legacy?.itemSubtotalPaise ??
        order.products.fold<int>(0, (s, p) => s + p.price) * 100;
    final productDiscountPaise =
        summary?.productDiscountPaise ?? legacy?.discountPaise ?? 0;
    final deliveryPartnerFeePaise =
        summary?.deliveryPartnerFeePaise ?? legacy?.deliveryPaise ?? 0;
    final smallCartFeePaise =
        summary?.smallCartFeePaise ?? legacy?.smallCartFeePaise ?? 0;
    final platformFeePaise =
        summary?.platformFeePaise ?? legacy?.platformFeePaise ?? 0;
    final totalGstPaise = summary?.totalGstPaise ?? legacy?.taxPaise ?? 0;
    final payOnDeliveryFeePaise = summary?.payOnDeliveryFeePaise ?? 0;
    final hasPayOnDelivery =
        summary?.hasPayOnDelivery ??
        order.paymentMethod?.toLowerCase() == 'cod';
    final grandTotalPaise =
        summary?.grandTotalPaise ??
        legacy?.grandTotalPaise ??
        order.payablePaise;
    final cashRoundOffPaise = summary?.cashRoundOffPaise ?? 0;
    final finalAmountPayablePaise =
        summary?.finalAmountPayablePaise ?? order.payablePaise;
    final paid = (order.paymentStatus ?? '').toLowerCase() == 'paid';

    return [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (logo != null)
                pw.Container(
                  width: 42,
                  height: 42,
                  margin: const pw.EdgeInsets.only(right: 10),
                  child: pw.Image(logo, fit: pw.BoxFit.cover),
                ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'OXRO',
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.orange,
                    ),
                  ),
                  pw.Text(
                    'Food Delivery',
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'INVOICE',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue900,
                ),
              ),
              pw.Text('Invoice No: ${order.id}'),
              pw.Text('Order ID: ${order.id}'),
              pw.Text('Date: $placedAt'),
              pw.Text('Status: ${_statusLabel(order.status)}'),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Divider(color: PdfColors.grey400),
      pw.SizedBox(height: 8),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'RESTAURANT',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(order.kitchenName ?? '-'),
                if (restaurant != null && restaurant.locality.isNotEmpty)
                  pw.Text(
                    restaurant.locality,
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                if (restaurant != null && restaurant.fssaiLicense.isNotEmpty)
                  pw.Text(
                    'FSSAI Lic. No. ${restaurant.fssaiLicense}',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
              ],
            ),
          ),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'DELIVERED TO',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Name: $customerName',
                  style: const pw.TextStyle(fontSize: 10),
                ),
                if (customerPhone.isNotEmpty)
                  pw.Text(
                    'Mobile: $customerPhone',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                pw.Text(addressText, style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Text('ITEMS', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.TableHelper.fromTextArray(
        headers: const ['Item', 'Qty', 'Unit Price', 'Total'],
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
        data: [
          for (final line in _productLines(order))
            [
              line.name,
              '${line.qty}',
              _money(line.unitPricePaise),
              _money(line.totalPaise),
            ],
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Text(
        'PAYMENT SUMMARY',
        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
      ),
      pw.SizedBox(height: 4),
      _pdfRow('Item Total', _money(itemTotalPaise)),
      if (productDiscountPaise > 0)
        _pdfRow('Product Discount', '-${_money(productDiscountPaise)}'),
      _pdfRow('GST (govt. taxes)', _money(totalGstPaise)),
      _pdfRow(
        'Delivery Partner Fee',
        deliveryPartnerFeePaise == 0 ? 'FREE' : _money(deliveryPartnerFeePaise),
      ),
      if (smallCartFeePaise > 0)
        _pdfRow('Small Cart Fee', _money(smallCartFeePaise)),
      _pdfRow('Platform Fee', _money(platformFeePaise)),
      if (hasPayOnDelivery)
        _pdfRow('Pay on Delivery Fee', _money(payOnDeliveryFeePaise)),
      pw.Divider(),
      _pdfRow('Grand Total', _money(grandTotalPaise), bold: true),
      if (cashRoundOffPaise != 0)
        _pdfRow('Cash Round Off', _money(cashRoundOffPaise)),
      _pdfRow(
        paid ? 'Amount Paid' : 'To Pay',
        _money(finalAmountPayablePaise),
        bold: true,
      ),
      pw.SizedBox(height: 10),
      pw.Text('Payment method: ${_paymentLabel(order)}'),
      if (order.instructions != null && order.instructions!.isNotEmpty)
        pw.Text('Note: ${order.instructions}'),
      pw.SizedBox(height: 8),
      pw.Text(
        'Prices are frozen at order time.',
        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey),
      ),
      pw.Text(
        'Thank you for ordering with OXRO.',
        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey),
      ),
    ];
  }

  static List<_InvoiceLine> _productLines(MockOrder order) {
    final grouped = <String, _InvoiceLine>{};
    for (final p in order.products) {
      final addons = p.selectedOptionsLabel;
      final key = '${p.id}|${p.price}|$addons';
      final existing = grouped[key];
      final name = addons.isEmpty ? p.name : '${p.name} ($addons)';
      grouped[key] = _InvoiceLine(
        name: name,
        qty: existing == null ? 1 : existing.qty + 1,
        unitPricePaise: p.price * 100,
        totalPaise: (existing?.totalPaise ?? 0) + p.price * 100,
      );
    }
    return grouped.values.toList();
  }

  static String _statusLabel(OrderStatus status) {
    switch (status) {
      case OrderStatus.processing:
        return 'Order confirmed';
      case OrderStatus.shipped:
        return 'Preparing';
      case OrderStatus.outForDelivery:
        return 'Out for delivery';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  static String _customerName(Map<String, dynamic>? addr) {
    final a = (addr?['name'] ?? '').toString().trim();
    if (a.isNotEmpty) return a;
    final b = (AddressStore.instance.address?.name ?? '').trim();
    if (b.isNotEmpty) return b;
    final p = (ProfileStore.instance.name ?? '').trim();
    return p.isNotEmpty ? p : 'Customer';
  }

  static String _customerPhone(Map<String, dynamic>? addr) {
    final a = (addr?['phone'] ?? '').toString().trim();
    if (a.isNotEmpty) return a;
    final b = (AddressStore.instance.address?.phone ?? '').trim();
    if (b.isNotEmpty) return b;
    return (ProfileStore.instance.phone ?? '').trim();
  }

  static String _address(Map<String, dynamic>? addr) {
    if (addr != null) {
      String pick(String k) => (addr[k] ?? '').toString().trim();
      final parts = [
        pick('line'),
        pick('city'),
        pick('state'),
        pick('pin'),
      ].where((p) => p.isNotEmpty).join(', ');
      final landmark = pick('landmark');
      final full = [
        if (parts.isNotEmpty) parts,
        if (landmark.isNotEmpty) 'Landmark: $landmark',
      ].join('\n');
      if (full.isNotEmpty) return full;
    }
    final a = AddressStore.instance.address;
    if (a == null) return 'No address on file';
    final parts = [
      a.line.trim(),
      a.city.trim(),
      (a.state ?? '').trim(),
      a.pin.trim(),
    ].where((p) => p.isNotEmpty).join(', ');
    final landmark = (a.landmark ?? '').trim();
    final full = [
      if (parts.isNotEmpty) parts,
      if (landmark.isNotEmpty) 'Landmark: $landmark',
    ].join('\n');
    return full.isEmpty ? 'No address on file' : full;
  }

  static String _paymentLabel(MockOrder order) {
    switch (order.paymentMethod?.toLowerCase()) {
      case 'upi':
        return 'UPI';
      case 'card':
        return 'Card';
      case 'wallet':
        return 'OXRO Money';
      case 'cod':
        return 'Pay on delivery';
      default:
        return order.paymentMethod ?? order.paymentStatus ?? 'Not recorded';
    }
  }

  static String _money(int paise) {
    final negative = paise < 0;
    final abs = paise.abs();
    final rupees = _group((abs ~/ 100).toString());
    final paisePart = (abs % 100).toString().padLeft(2, '0');
    return '${negative ? '-' : ''}₹$rupees.$paisePart';
  }

  static String _group(String digits) {
    final reversed = digits.split('').reversed.toList();
    final groups = <String>[
      reversed
          .sublist(0, reversed.length < 3 ? reversed.length : 3)
          .reversed
          .join(),
    ];
    for (var i = 3; i < reversed.length; i += 2) {
      groups.add(
        reversed
            .sublist(i, i + 2 > reversed.length ? reversed.length : i + 2)
            .reversed
            .join(),
      );
    }
    return groups.reversed.join(',');
  }

  static pw.Widget _pdfRow(String label, String value, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(child: pw.Text(label)),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  static Future<InvoiceSaveResult> saveInvoiceResult(String orderId) async {
    final existing = _inFlight;
    if (existing != null) return existing;
    final future = _saveInternal(orderId);
    _inFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight, future)) _inFlight = null;
    }
  }

  static Future<File> saveInvoice(String orderId) async {
    final result = await saveInvoiceResult(orderId);
    return result.file;
  }

  static Future<void> shareInvoice(String orderId) async {
    final result = await saveInvoiceResult(orderId);
    final box =
        WidgetsBinding.instance.platformDispatcher.views.first.physicalSize;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(result.file.path, mimeType: 'application/pdf')],
        subject: 'OXRO Invoice $orderId',
        sharePositionOrigin: Rect.fromLTWH(0, 0, box.width, box.height),
      ),
    );
  }

  static Future<bool> openPdf(File file, {String? contentUri}) async {
    final target = (contentUri != null && contentUri.isNotEmpty)
        ? Uri.tryParse(contentUri)
        : Uri.file(file.path);
    if (target == null) return false;
    try {
      return await launchUrl(target, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static Future<Uint8List> buildBytes(String orderId) async {
    final doc = await _buildDocument(_order(orderId));
    final bytes = await doc.save();
    return Uint8List.fromList(bytes);
  }
}

class _InvoiceLine {
  const _InvoiceLine({
    required this.name,
    required this.qty,
    required this.unitPricePaise,
    required this.totalPaise,
  });

  final String name;
  final int qty;
  final int unitPricePaise;
  final int totalPaise;
}
