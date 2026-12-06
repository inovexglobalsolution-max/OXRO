import 'package:flutter/material.dart';
import 'dart:async';

import 'package:oxro_pricing/oxro_pricing.dart';

import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/app/repositories/order_repo.dart';
import 'package:oxro/features/bag/presentation/bag_style.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/bill_summary.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';

class BagBillCard extends StatefulWidget {
  const BagBillCard({
    super.key,
    required this.store,
    required this.quote,
    required this.lines,
    this.onBillChanged,
  });

  final CartStore store;
  final OrderQuote quote;
  final List<CartLine> lines;
  final ValueChanged<BillSummary?>? onBillChanged;

  @override
  State<BagBillCard> createState() => _BagBillCardState();
}

class _BagBillCardState extends State<BagBillCard> {
  bool _open = false;
  BillSummary? _billSummary;
  String? _quoteSignature;
  String? _quoteError;

  @override
  void initState() {
    super.initState();
    CartStore.instance.addListener(_quoteChanged);
    PaymentStore.instance.addListener(_quoteChanged);
    _quoteChanged();
  }

  @override
  void dispose() {
    CartStore.instance.removeListener(_quoteChanged);
    PaymentStore.instance.removeListener(_quoteChanged);
    super.dispose();
  }

  void _toggle() {
    setState(() => _open = !_open);
  }

  void _quoteChanged() {
    if (!mounted) return;
    if (!CustomerIdentity.networkEnabled &&
        OrderRepo.debugQuoteOverride == null) {
      return;
    }
    final cart = CartStore.instance;
    if (cart.lines.isEmpty) return;
    final distance =
        RestaurantRepo.byId(cart.restaurantId ?? '')?.distanceKm ?? 0.0;
    final signature =
        '${cart.lines.map((l) => '${l.product.id}:${l.product.price}:${l.qty}').join('|')}|${PaymentStore.instance.method.name}|${PaymentStore.instance.tipPaise}|${PaymentStore.instance.discount}|$distance';
    if (signature == _quoteSignature) return;
    _quoteSignature = signature;
    unawaited(_loadBillSummary(distance));
  }

  Future<void> _loadBillSummary(double distanceKm) async {
    final cart = CartStore.instance;
    final pay = PaymentStore.instance;
    final summary = await OrderRepo().quoteBill(
      products: [
        for (final l in cart.lines)
          for (var i = 0; i < l.qty; i++)
            {'id': l.product.id, 'price': l.product.price},
      ],
      distanceKm: distanceKm,
      paymentMethod: pay.method.name,
      tipPaise: pay.tipPaise,
      discountPaise: pay.discount * 100,
      restaurantId: cart.restaurantId,
    );
    if (!mounted) return;
    setState(() {
      _billSummary = summary;
      _quoteError = OrderRepo.lastQuoteError;
    });
    widget.onBillChanged?.call(summary);
  }

  void _retryBill() {
    _quoteSignature = null;
    _quoteChanged();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final quote = widget.quote;
    final summary = _billSummary;
    final useServer = summary != null;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 300 + widget.lines.length * 60),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) {
        final t = v.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - t)),
            child: Container(
              padding: EdgeInsets.all(context.rs(14)),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: BagStyle.lineSoft),
                boxShadow: [
                  BoxShadow(
                    color: BagStyle.navy950.withValues(alpha: 0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const ValueKey('bag_bill_toggle'),
                      onTap: _toggle,
                      borderRadius: BorderRadius.circular(10),
                      child: Semantics(
                        button: true,
                        expanded: _open,
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: BagStyle.navy800.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: const Icon(
                                Icons.receipt_outlined,
                                size: 17,
                                color: BagStyle.navy800,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Total Bill',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: BagStyle.slate500,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          '${store.count} items',
                                          key: ValueKey(
                                            'bag_bill_count_${store.count}',
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: BagStyle.ink,
                                          ),
                                        ),
                                      ),
                                      if (store.savings > 0) ...[
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            'saved ${Product.inr(store.savings)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: BagStyle.emerald,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                Money.inr(
                                  useServer
                                      ? summary.finalAmountPayablePaise
                                      : quote.grandTotalPaise,
                                ),
                                key: ValueKey(
                                  'bag_bill_total_${useServer ? summary.finalAmountPayablePaise : quote.grandTotalPaise}',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: BagStyle.ink,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              _open
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 21,
                              color: BagStyle.slate500,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (store.savings > 0) ...[
                    const SizedBox(height: 9),
                    Container(
                      key: const ValueKey('bag_bill_saved'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: BagStyle.emerald.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: BagStyle.emerald.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Text(
                        'You saved ${Product.inr(store.savings)} on this order',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: BagStyle.emerald,
                        ),
                      ),
                    ),
                  ],
                  if (_quoteError != null && !useServer)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Couldn\u2019t load bill from OXRO ($_quoteError). Showing estimate.',
                              key: const ValueKey('bag_bill_unavailable'),
                              style: const TextStyle(
                                fontSize: 11,
                                color: BagStyle.slate500,
                              ),
                            ),
                          ),
                          GestureDetector(
                            key: const ValueKey('bag_bill_retry'),
                            onTap: _retryBill,
                            child: const Text(
                              'Retry',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: BagStyle.navy800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: _open
                        ? Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Column(
                              key: const ValueKey('bag_bill_details'),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ...widget.lines.map(
                                  (line) => Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: _dishRow(context, line),
                                  ),
                                ),
                                const Divider(
                                  height: 14,
                                  color: BagStyle.lineSoft,
                                ),
                                _billRow(
                                  context,
                                  'Item total',
                                  Money.inr(
                                    useServer
                                        ? summary.itemTotalPaise
                                        : quote.itemSubtotalPaise,
                                  ),
                                  null,
                                  'items_${useServer ? summary.itemTotalPaise : quote.itemSubtotalPaise}',
                                ),
                                if (useServer
                                    ? summary.productDiscountPaise > 0
                                    : store.savings > 0) ...[
                                  const SizedBox(height: 2),
                                  _billRow(
                                    context,
                                    'Product discount',
                                    '-${useServer ? Money.inr(summary.productDiscountPaise) : Product.inr(store.savings)}',
                                    BagStyle.emerald,
                                    'productdisc_${useServer ? summary.productDiscountPaise : store.savings}',
                                  ),
                                ],
                                if (useServer && summary.totalGstPaise > 0) ...[
                                  const SizedBox(height: 2),
                                  _billRow(
                                    context,
                                    'GST (govt. taxes)',
                                    Money.inr(summary.totalGstPaise),
                                    null,
                                    'gst_${summary.totalGstPaise}',
                                  ),
                                ],
                                if ((useServer
                                        ? summary.packagingPaise
                                        : quote.packagingPaise) >
                                    0) ...[
                                  const SizedBox(height: 2),
                                  _billRow(
                                    context,
                                    'Packaging',
                                    Money.inr(
                                      useServer
                                          ? summary.packagingPaise
                                          : quote.packagingPaise,
                                    ),
                                    null,
                                    'pack_${useServer ? summary.packagingPaise : quote.packagingPaise}',
                                  ),
                                ],
                                const SizedBox(height: 2),
                                _billRow(
                                  context,
                                  'Delivery fee',
                                  (useServer
                                              ? summary.deliveryPartnerFeePaise
                                              : quote.deliveryFeePaise) ==
                                          0
                                      ? 'FREE'
                                      : Money.inr(
                                          useServer
                                              ? summary.deliveryPartnerFeePaise
                                              : quote.deliveryFeePaise,
                                        ),
                                  (useServer
                                              ? summary.deliveryPartnerFeePaise
                                              : quote.deliveryFeePaise) ==
                                          0
                                      ? BagStyle.emerald
                                      : null,
                                  'delivery_${useServer ? summary.deliveryPartnerFeePaise : quote.deliveryFeePaise}',
                                ),
                                const SizedBox(height: 2),
                                _billRow(
                                  context,
                                  'Small cart fee',
                                  (useServer
                                              ? summary.smallCartFeePaise
                                              : quote.smallCartFeePaise) ==
                                          0
                                      ? 'FREE'
                                      : Money.inr(
                                          useServer
                                              ? summary.smallCartFeePaise
                                              : quote.smallCartFeePaise,
                                        ),
                                  (useServer
                                              ? summary.smallCartFeePaise
                                              : quote.smallCartFeePaise) ==
                                          0
                                      ? BagStyle.emerald
                                      : null,
                                  'smallcart_${useServer ? summary.smallCartFeePaise : quote.smallCartFeePaise}',
                                ),
                                const SizedBox(height: 2),
                                _billRow(
                                  context,
                                  'Platform fee',
                                  (useServer
                                              ? summary.platformFeePaise
                                              : quote.platformFeePaise) ==
                                          0
                                      ? 'FREE'
                                      : Money.inr(
                                          useServer
                                              ? summary.platformFeePaise
                                              : quote.platformFeePaise,
                                        ),
                                  (useServer
                                              ? summary.platformFeePaise
                                              : quote.platformFeePaise) ==
                                          0
                                      ? BagStyle.emerald
                                      : null,
                                  'platform_${useServer ? summary.platformFeePaise : quote.platformFeePaise}',
                                ),
                                if (summary != null &&
                                    summary.payOnDeliveryFeePaise > 0) ...[
                                  const SizedBox(height: 2),
                                  _billRow(
                                    context,
                                    'Pay on delivery fee',
                                    Money.inr(summary.payOnDeliveryFeePaise),
                                    null,
                                    'cod_${summary.payOnDeliveryFeePaise}',
                                  ),
                                ],
                                if ((useServer ? 0 : quote.tipPaise) > 0) ...[
                                  const SizedBox(height: 2),
                                  _billRow(
                                    context,
                                    'Delivery tip',
                                    Money.inr(quote.tipPaise),
                                    null,
                                    'tip_${quote.tipPaise}',
                                  ),
                                ],
                                if (!useServer && quote.discountPaise > 0) ...[
                                  const SizedBox(height: 2),
                                  _billRow(
                                    context,
                                    'Coupon',
                                    '-${Money.inr(quote.discountPaise)}',
                                    BagStyle.emerald,
                                    'coupon_${quote.discountPaise}',
                                  ),
                                ],
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  child: Divider(
                                    height: 1,
                                    color: BagStyle.lineSoft,
                                  ),
                                ),
                                SizedBox(
                                  height: 26,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      const Text(
                                        'To Pay',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: BagStyle.ink,
                                        ),
                                      ),
                                      const Spacer(),
                                      AnimatedSwitcher(
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        transitionBuilder: (child, anim) =>
                                            ScaleTransition(
                                              scale: anim,
                                              child: child,
                                            ),
                                        child: Text(
                                          Money.inr(
                                            useServer
                                                ? summary
                                                      .finalAmountPayablePaise
                                                : quote.grandTotalPaise,
                                          ),
                                          key: ValueKey(
                                            'bag_total_${useServer ? summary.finalAmountPayablePaise : quote.grandTotalPaise}',
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: BagStyle.ink,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _dishRow(BuildContext context, CartLine line) {
    final suffix = line.size == null ? '' : '_${line.size}';
    final name = line.size == null
        ? line.product.name
        : '${line.product.name} - ${line.size}';
    return Row(
      key: ValueKey('bag_bill_dish_${line.product.id}$suffix'),
      children: [
        Expanded(
          child: Text(
            '${line.qty} x $name',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: BagStyle.slate500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          Product.inr(line.product.price * line.qty),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: BagStyle.ink,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _billRow(
    BuildContext context,
    String label,
    String value,
    Color? color,
    String flashKey,
  ) {
    return SizedBox(
      height: 24,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: BagStyle.slate500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: TweenAnimationBuilder<double>(
              key: ValueKey('billflash_$flashKey'),
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
              builder: (context, v, _) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: BagStyle.navy800.withValues(alpha: 0.16 * (1 - v)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, anim) =>
                      ScaleTransition(scale: anim, child: child),
                  child: Text(
                    value,
                    key: ValueKey('billval_$flashKey'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: color ?? BagStyle.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
