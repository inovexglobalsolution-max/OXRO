import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';

import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/food_image.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/app/widgets/press_scale.dart';
import 'package:oxro/features/account/data/profile_store.dart';
import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/invoice_pdf_service.dart';
import 'package:oxro/features/orders/data/order_pricing.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/widgets/order_details_style.dart';
import 'package:oxro/features/orders/presentation/widgets/quick_review_sheet.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';

/// Order Details / Invoice body.
///
/// `OrderDetailsScreen` uses the non-lazy column variant so every bill row and
/// the bottom actions stay findable after large scrolls. `InvoiceScreen` keeps
/// a real `ListView` because its widget test drags the list by type.
class InvoiceView extends StatefulWidget {
  const InvoiceView({
    super.key,
    required this.orderId,
    this.showRating = false,
    this.scrollAsList = false,
  });

  final String orderId;
  final bool showRating;
  final bool scrollAsList;

  @override
  State<InvoiceView> createState() => _InvoiceViewState();
}

class _InvoiceViewState extends State<InvoiceView> {
  bool _downloading = false;
  bool _sharing = false;
  bool _reordering = false;

  MockOrder? get _order {
    final matches = OrderStore.instance.all.where(
      (o) => o.id == widget.orderId,
    );
    return matches.isEmpty ? null : matches.first;
  }

  Future<void> _download() async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      final result = await InvoicePdfService.saveInvoiceResult(widget.orderId);
      if (!mounted) return;
      showOxroSnack(
        context,
        'Invoice downloaded successfully',
        action: SnackBarAction(
          label: 'Open',
          textColor: Colors.white,
          onPressed: () {
            InvoicePdfService.openPdf(
              result.file,
              contentUri: result.contentUri,
            );
          },
        ),
      );
    } catch (_) {
      if (mounted) showOxroSnack(context, 'Could not download invoice');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await InvoicePdfService.shareInvoice(widget.orderId);
    } catch (_) {
      if (mounted) showOxroSnack(context, 'Could not share invoice');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _copyOrderId(String id) async {
    try {
      await Clipboard.setData(ClipboardData(text: id));
      if (mounted) showOxroSnack(context, 'Copied Order ID $id');
    } catch (_) {
      if (mounted) showOxroSnack(context, 'Could not copy Order ID');
    }
  }

  Future<void> _reorder(MockOrder order) async {
    if (_reordering || order.products.isEmpty) return;
    final cart = CartStore.instance;
    if (cart.belongsToOtherRestaurant(order.products.first)) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace bag?'),
          content: Text(
            'Your bag has items from '
            '${cart.restaurantName ?? 'another restaurant'}. '
            'Reordering from ${order.kitchenName ?? 'this restaurant'} '
            'will clear it.',
          ),
          actions: [
            TextButton(
              key: const ValueKey('reorder_replace_no'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep bag'),
            ),
            TextButton(
              key: const ValueKey('reorder_replace_yes'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }
    setState(() => _reordering = true);
    try {
      final n = OrderStore.instance.reorder(order.id);
      if (mounted) showOxroSnack(context, 'Added back to Bag ($n)');
    } finally {
      if (mounted) setState(() => _reordering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    if (order == null) {
      return const Center(child: Text('Order not found'));
    }

    final bill = order.bill;
    final products = order.products;
    final restaurant = RestaurantRepo.byId(order.restaurantId ?? '');
    final imageUrl = products.isEmpty
        ? null
        : products.first.imageUrl ?? 'assets/orders/food_dosa.jpg';
    final locality = restaurant?.locality ?? order.date;

    final grouped = <int, _Line>{};
    for (final p in products) {
      final existing = grouped[p.id];
      grouped[p.id] = _Line(
        product: p,
        qty: existing == null ? 1 : existing.qty + 1,
      );
    }
    final lines = grouped.values.toList();

    final snapshot = order.deliveryAddressSnapshot;
    final stored = AddressStore.instance.address;

    String pick(String? value) =>
        value?.trim().isNotEmpty == true ? value!.trim() : '';

    final name = pick(snapshot?['name']?.toString()) != ''
        ? pick(snapshot?['name']?.toString())
        : pick(stored?.name) != ''
        ? pick(stored?.name)
        : pick(ProfileStore.instance.name) != ''
        ? pick(ProfileStore.instance.name)
        : 'Customer';
    final phone = pick(snapshot?['phone']?.toString()) != ''
        ? pick(snapshot?['phone']?.toString())
        : pick(stored?.phone) != ''
        ? pick(stored?.phone)
        : pick(ProfileStore.instance.phone);

    String addressLine = '';
    if (snapshot != null) {
      addressLine = [
        pick(snapshot['line']?.toString()),
        pick(snapshot['city']?.toString()),
        pick(snapshot['pin']?.toString()),
        pick(snapshot['state']?.toString()),
      ].where((part) => part.isNotEmpty).join(', ');
      final landmark = pick(snapshot['landmark']?.toString());
      if (landmark.isNotEmpty) {
        addressLine = '$addressLine\nLandmark: $landmark';
      }
    } else if (stored != null) {
      addressLine =
          '${stored.line}, ${stored.city} - ${stored.pin}'
          '${stored.state != null && stored.state!.isNotEmpty ? ', ${stored.state}' : ''}';
      if (stored.landmark != null && stored.landmark!.isNotEmpty) {
        addressLine = '$addressLine\nLandmark: ${stored.landmark}';
      }
    }

    final content = <Widget>[
      _restaurantCard(
        context,
        order,
        imageUrl: imageUrl,
        locality: locality,
        lines: lines,
      ),
      if (widget.showRating && order.status == OrderStatus.delivered) ...[
        SizedBox(height: context.rs(12)),
        _rateCard(context, order),
      ],
      SizedBox(height: context.rs(12)),
      _billCard(context, order, bill: bill, products: products),
      SizedBox(height: context.rs(12)),
      _customerCard(
        context,
        name: name,
        phone: phone,
        addressLine: addressLine,
        paymentLabel: _paymentLabel(order),
      ),
      SizedBox(height: context.rs(14)),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: context.rs(4)),
        child: Text(
          'FSSAI Lic. No. 12423018000412',
          style: OrderDetailsStyle.text(
            11,
            color: OrderDetailsStyle.muted,
            numbers: true,
          ).copyWith(letterSpacing: 0.3),
        ),
      ),
    ];

    final body = widget.scrollAsList
        ? ListView(
            scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
            padding: EdgeInsets.fromLTRB(context.padX, 16, context.padX, 24),
            children: content,
          )
        : SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(context.padX, 16, context.padX, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: content,
            ),
          );

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [OrderDetailsStyle.ice, OrderDetailsStyle.pale, Colors.white],
          stops: [0, 0.5, 1],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(context),
            Expanded(child: body),
            _bottom(context, order),
          ],
        ),
      ),
    );
  }

  String _paymentLabel(MockOrder order) {
    final method = order.paymentMethod;
    if (method != null && method.isNotEmpty) {
      switch (method) {
        case 'upi':
          return 'UPI';
        case 'card':
          return 'Card';
        case 'wallet':
          return 'OXRO Money';
        case 'cod':
          return 'Pay on delivery';
        default:
          return method;
      }
    }
    final status = order.paymentStatus;
    if (status == 'paid') return 'Paid';
    if (status == 'pending') return 'Pending';
    return 'Pay on delivery';
  }

  Widget _circle(
    IconData icon, {
    double size = 36,
    double iconSize = 16,
    VoidCallback? onTap,
    String? tooltip,
    bool bordered = false,
  }) {
    final content = Ink(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: OrderDetailsStyle.ice,
        shape: BoxShape.circle,
        border: bordered
            ? Border.all(color: OrderDetailsStyle.blue.withValues(alpha: 0.5))
            : null,
      ),
      child: Icon(icon, color: OrderDetailsStyle.navy, size: iconSize),
    );
    if (onTap == null) return content;
    return Tooltip(
      message: tooltip ?? '',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: content,
      ),
    );
  }

  Widget _card(BuildContext context, Widget child) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(context.rs(14)),
    decoration: OrderDetailsStyle.card,
    child: child,
  );

  Widget _header(BuildContext context) => ClipRect(
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Material(
        color: Colors.white.withValues(alpha: 0.9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: OrderDetailsStyle.blue.withValues(alpha: 0.4),
              ),
            ),
          ),
          child: Row(
            children: [
              _circle(
                Icons.arrow_back,
                onTap: () => Navigator.of(context).maybePop(),
                tooltip: 'Back',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'OXRO',
                      style: OrderDetailsStyle.text(
                        10,
                        color: OrderDetailsStyle.gold,
                        bold: true,
                      ),
                    ),
                    Text(
                      'Order Details',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OrderDetailsStyle.text(
                        18,
                        color: OrderDetailsStyle.navy,
                        bold: true,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => showOxroSnack(context, 'Support coming soon'),
                borderRadius: BorderRadius.circular(100),
                child: Ink(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: OrderDetailsStyle.ice,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.sms_outlined,
                        size: 13,
                        color: OrderDetailsStyle.navy,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Support',
                        style: OrderDetailsStyle.text(
                          12,
                          color: OrderDetailsStyle.navy,
                          bold: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _restaurantCard(
    BuildContext context,
    MockOrder order, {
    required String? imageUrl,
    required String locality,
    required List<_Line> lines,
  }) {
    return _card(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FoodImage(
                imageUrl: imageUrl ?? 'assets/orders/food_dosa.jpg',
                colors: const [OrderDetailsStyle.navy, OrderDetailsStyle.ice],
                icon: Icons.restaurant,
                width: 52,
                height: 52,
                radius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kitchen',
                      style: OrderDetailsStyle.text(
                        10,
                        color: OrderDetailsStyle.muted,
                        bold: true,
                      ),
                    ),
                    Text(
                      order.kitchenName ?? 'Restaurant',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: OrderDetailsStyle.text(
                        16,
                        color: OrderDetailsStyle.navy,
                        bold: true,
                        height: 22 / 16,
                      ),
                    ),
                    Text(
                      locality,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OrderDetailsStyle.text(
                        12,
                        color: OrderDetailsStyle.muted,
                        height: 17 / 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _circle(
                Icons.call_outlined,
                size: 40,
                iconSize: 18,
                bordered: true,
                tooltip: 'Call restaurant',
                onTap: () => showOxroSnack(context, 'Restaurant call'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(
            height: 1,
            thickness: 1,
            color: OrderDetailsStyle.blue.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Order ID: #',
                style: OrderDetailsStyle.text(
                  13,
                  color: OrderDetailsStyle.muted,
                ),
              ),
              Flexible(
                child: Text(
                  order.id.length > 4
                      ? order.id.substring(order.id.length - 4)
                      : order.id,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OrderDetailsStyle.text(
                    13,
                    color: OrderDetailsStyle.navy,
                    numbers: true,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Material(
                color: OrderDetailsStyle.ice,
                borderRadius: BorderRadius.circular(4),
                child: InkWell(
                  onTap: () => _copyOrderId(order.id),
                  borderRadius: BorderRadius.circular(4),
                  child: const Tooltip(
                    message: 'Copy Order ID',
                    child: SizedBox(
                      width: 26,
                      height: 26,
                      child: Icon(
                        Icons.copy_outlined,
                        size: 13,
                        color: OrderDetailsStyle.navy,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'ITEMS',
            style: OrderDetailsStyle.text(
              10,
              color: OrderDetailsStyle.muted,
              bold: true,
            ).copyWith(letterSpacing: 1),
          ),
          const SizedBox(height: 8),
          if (lines.isEmpty)
            Text(
              'Itemised lines unavailable',
              style: OrderDetailsStyle.text(13, color: OrderDetailsStyle.muted),
            )
          else
            for (final line in lines) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${line.qty} ×',
                    style: OrderDetailsStyle.text(
                      13,
                      color: OrderDetailsStyle.muted,
                      numbers: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      line.product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: OrderDetailsStyle.text(
                        15,
                        color: OrderDetailsStyle.ink,
                        bold: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    OrderDetailsStyle.money(
                      line.product.price * line.qty * 100,
                      whole: true,
                    ),
                    style: OrderDetailsStyle.text(
                      15,
                      color: OrderDetailsStyle.navy,
                      bold: true,
                      numbers: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          if (order.instructions != null &&
              order.instructions!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Note',
              style: OrderDetailsStyle.text(
                10,
                color: OrderDetailsStyle.muted,
                bold: true,
              ).copyWith(letterSpacing: 1),
            ),
            const SizedBox(height: 2),
            Text(
              order.instructions!,
              style: OrderDetailsStyle.text(13, color: OrderDetailsStyle.muted),
            ),
          ],
          if (order.cutleryOptIn != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  'Cutlery',
                  style: OrderDetailsStyle.text(
                    12,
                    color: OrderDetailsStyle.muted,
                  ),
                ),
                const Spacer(),
                Text(
                  order.cutleryOptIn! ? 'Opted in' : 'Not requested',
                  style: OrderDetailsStyle.text(
                    12,
                    color: OrderDetailsStyle.ink,
                    bold: true,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _billCard(
    BuildContext context,
    MockOrder order, {
    required OrderBill? bill,
    required List<Product> products,
  }) {
    final itemTotalPaise =
        bill?.itemSubtotalPaise ??
        products.fold<int>(0, (sum, p) => sum + p.price) * 100;
    final packagingPaise = bill?.packagingPaise ?? 0;
    final taxPaise = bill?.taxPaise ?? 0;
    final deliveryPaise = bill?.deliveryPaise ?? 0;
    final smallCartPaise = bill?.smallCartFeePaise ?? 0;
    final platformPaise = bill?.platformFeePaise ?? 0;
    final tipPaise = bill?.tipPaise ?? 0;
    final donationPaise = bill?.donationPaise ?? 0;
    final discountPaise = bill?.discountPaise ?? 0;
    final grandTotalPaise = bill?.grandTotalPaise ?? itemTotalPaise;
    final summary = order.billSummary;

    return _card(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _circle(Icons.receipt_long_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PAYMENT SUMMARY',
                      style: OrderDetailsStyle.text(
                        10,
                        color: OrderDetailsStyle.muted,
                        bold: true,
                      ).copyWith(letterSpacing: 1),
                    ),
                    Text(
                      'Bill Summary',
                      style: OrderDetailsStyle.text(
                        18,
                        color: OrderDetailsStyle.navy,
                        bold: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(
            height: 1,
            thickness: 1,
            color: OrderDetailsStyle.blue.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 12),
          if (summary != null) ...[
            _billRow('Item total', summary.itemTotalPaise),
            if (summary.productDiscountPaise > 0)
              _billRow('Product Discount', -summary.productDiscountPaise),
            _billRow('GST (govt. taxes)', summary.totalGstPaise),
            _billRow(
              'Delivery partner fee',
              summary.deliveryPartnerFeePaise,
              displayValue: summary.deliveryPartnerFeePaise == 0
                  ? 'FREE'
                  : null,
            ),
            if (summary.smallCartFeePaise > 0)
              _billRow('Small Cart Fee', summary.smallCartFeePaise),
            _billRow('Platform fee', summary.platformFeePaise),
            if (summary.hasPayOnDelivery)
              _billRow('Pay on delivery fee', summary.payOnDeliveryFeePaise),

            const SizedBox(height: 4),
            const SizedBox(
              height: 1,
              width: double.infinity,
              child: CustomPaint(painter: OrderDashedLine()),
            ),
            const SizedBox(height: 8),
            _billRow('Grand Total', summary.grandTotalPaise, bold: true),
            if (summary.cashRoundOffPaise != 0)
              _billRow(
                'Cash Round Off',
                summary.cashRoundOffPaise,
                keyName: 'invoice_cash_round_off',
              ),
            const SizedBox(height: 4),
            _billRow(
              'To pay',
              summary.finalAmountPayablePaise,
              keyName: 'invoice_final_amount',
              primary: true,
            ),
          ] else ...[
            _billRow('Item total', itemTotalPaise),
            if (packagingPaise > 0)
              _billRow('Restaurant packaging', packagingPaise),
            if (taxPaise > 0) _billRow('GST (govt. taxes)', taxPaise),
            _billRow('Delivery partner fee', deliveryPaise),
            if (smallCartPaise > 0) _billRow('Small cart fee', smallCartPaise),
            _billRow('Platform fee', platformPaise),
            if (tipPaise > 0) _billRow('Delivery partner tip', tipPaise),
            if (donationPaise > 0)
              _billRow('OXRO Foundation donation', donationPaise),
            if (discountPaise > 0) _billRow('Discount', -discountPaise),
            const SizedBox(height: 4),
            const SizedBox(
              height: 1,
              width: double.infinity,
              child: CustomPaint(painter: OrderDashedLine()),
            ),
            const SizedBox(height: 8),
            _billRow('Grand Total', grandTotalPaise, bold: true),
            const SizedBox(height: 4),
            _billRow('To pay', order.payablePaise, primary: true),
          ],
        ],
      ),
    );
  }

  static String _money(int paise) {
    final negative = paise < 0;
    final abs = paise.abs();
    final raw = (abs ~/ 100).toString();
    final reversed = raw.split('').reversed.toList();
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
    final grouped = groups.reversed.join(',');
    return '${negative ? '-' : ''}₹$grouped.${(abs % 100).toString().padLeft(2, '0')}';
  }

  Widget _billRow(
    String label,
    int paise, {
    bool bold = false,
    bool primary = false,
    String? keyName,
    Color? valueColor,
    String? displayValue,
  }) {
    final size = primary ? 16.0 : (bold ? 15.0 : 13.0);
    return Padding(
      key: keyName == null ? null : ValueKey(keyName),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: OrderDetailsStyle.text(
                size,
                color: primary
                    ? OrderDetailsStyle.navy
                    : (bold ? OrderDetailsStyle.ink : OrderDetailsStyle.muted),
                bold: bold || primary,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                displayValue ?? _money(paise),
                maxLines: 1,
                style: OrderDetailsStyle.text(
                  size,
                  color:
                      valueColor ??
                      (primary
                          ? OrderDetailsStyle.navy
                          : OrderDetailsStyle.ink),
                  bold: bold || primary,
                  numbers: true,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _customerCard(
    BuildContext context, {
    required String name,
    required String phone,
    required String addressLine,
    required String paymentLabel,
  }) {
    return _card(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DELIVERED TO',
            style: OrderDetailsStyle.text(
              10,
              color: OrderDetailsStyle.muted,
              bold: true,
            ).copyWith(letterSpacing: 1),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _circle(Icons.person, size: 40, iconSize: 18),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OrderDetailsStyle.text(
                        16,
                        color: OrderDetailsStyle.navy,
                        bold: true,
                      ),
                    ),
                    if (phone.isNotEmpty)
                      Text(
                        phone,
                        style: OrderDetailsStyle.text(
                          12,
                          color: OrderDetailsStyle.muted,
                          numbers: true,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(
            height: 1,
            thickness: 1,
            color: OrderDetailsStyle.blue.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 12),
          _info(
            Icons.account_balance_wallet_outlined,
            'Payment method',
            'Paid via: $paymentLabel',
          ),
          const SizedBox(height: 12),
          _info(
            Icons.location_on_outlined,
            'Delivery address',
            addressLine.isEmpty ? 'No address on file' : addressLine,
          ),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String title, String subtitle) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Icon(icon, color: OrderDetailsStyle.navy, size: 16),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: OrderDetailsStyle.text(
                15,
                color: OrderDetailsStyle.ink,
                bold: true,
                height: 20 / 15,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: OrderDetailsStyle.text(
                12,
                color: OrderDetailsStyle.muted,
                height: 17 / 12,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _bottom(BuildContext context, MockOrder order) => Material(
    color: Colors.white.withValues(alpha: 0.95),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: OrderDetailsStyle.blue.withValues(alpha: 0.4)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: PressScale(
                key: const ValueKey('invoice_download'),
                onTap: _downloading ? null : _download,
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: OrderDetailsStyle.ice,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: OrderDetailsStyle.blue.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_downloading)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: OrderDetailsStyle.navy,
                          ),
                        )
                      else
                        const Icon(
                          Icons.receipt_long_outlined,
                          size: 16,
                          color: OrderDetailsStyle.navy,
                        ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _downloading ? 'Downloading...' : 'Invoice',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OrderDetailsStyle.text(
                            13,
                            color: OrderDetailsStyle.navy,
                            bold: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            PressScale(
              key: const ValueKey('invoice_share'),
              onTap: _sharing ? null : _share,
              child: Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: OrderDetailsStyle.ice,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: OrderDetailsStyle.blue.withValues(alpha: 0.5),
                  ),
                ),
                child: _sharing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: OrderDetailsStyle.navy,
                        ),
                      )
                    : const Icon(
                        Icons.share_outlined,
                        size: 18,
                        color: OrderDetailsStyle.navy,
                      ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PressScale(
                onTap: _reordering ? null : () => _reorder(order),
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: OrderDetailsStyle.navy,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_reordering)
                        const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      else
                        const Icon(Icons.replay, size: 15, color: Colors.white),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Reorder',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OrderDetailsStyle.text(
                            13,
                            color: Colors.white,
                            bold: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _rateCard(BuildContext context, MockOrder order) {
    return _card(
      context,
      ListenableBuilder(
        listenable: OrderRatingStore.instance,
        builder: (context, _) {
          final rated = OrderRatingStore.instance.hasPartnerRated(order.id);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Rate your order',
                style: OrderDetailsStyle.text(
                  14,
                  color: OrderDetailsStyle.ink,
                  bold: true,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Your feedback helps the partner and the kitchen improve.',
                style: OrderDetailsStyle.text(
                  12,
                  color: OrderDetailsStyle.muted,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: ValueKey('order_rate_partner_${order.id}'),
                onPressed: () => showQuickReviewSheet(
                  context,
                  orderId: order.id,
                  restaurantId: order.restaurantId,
                  restaurantName: order.kitchenName ?? '',
                  imageUrl: order.products.isEmpty
                      ? null
                      : order.products.first.imageUrl,
                  products: order.products,
                  initialStars: 5,
                ),
                icon: const Icon(Icons.star_border_rounded, size: 17),
                label: Text(rated ? 'Edit your rating ★' : 'Rate this order'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: OrderDetailsStyle.navy,
                  side: const BorderSide(color: OrderDetailsStyle.navy),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Line {
  const _Line({required this.product, required this.qty});
  final Product product;
  final int qty;
}
