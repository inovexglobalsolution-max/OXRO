import 'package:flutter/material.dart';
import 'package:oxro_pricing/oxro_pricing.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/app/widgets/press_scale.dart';
import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/data/invoice_pdf_service.dart';
import 'package:oxro/features/orders/presentation/screens/rate_delivery_partner_screen.dart';
import 'package:oxro/features/orders/presentation/screens/rate_restaurant_screen.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';

/// Full invoice body, reused by both [InvoiceScreen] and [OrderDetailsScreen].
class InvoiceView extends StatefulWidget {
  const InvoiceView({
    super.key,
    required this.orderId,
    this.showRating = false,
  });

  final String orderId;
  final bool showRating;

  @override
  State<InvoiceView> createState() => _InvoiceViewState();
}

class _InvoiceViewState extends State<InvoiceView> {
  bool _downloading = false;
  bool _sharing = false;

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
      await InvoicePdfService.saveInvoice(widget.orderId);
      if (mounted) showOxroSnack(context, 'Invoice downloaded');
    } catch (e) {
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
    } catch (e) {
      if (mounted) showOxroSnack(context, 'Could not share invoice');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final bill = order?.bill;
    final products = order?.products ?? const <Product>[];
    final instructions = order?.instructions;
    final cutleryOptIn = order?.cutleryOptIn;
    final cfgVersion = bill?.configVersion ?? 1;
    final addrSnapshot = order?.deliveryAddressSnapshot;
    final addr = addrSnapshot != null ? null : AddressStore.instance.address;

    String paymentLabel() {
      final m = order?.paymentMethod;
      if (m != null && m.isNotEmpty) {
        switch (m) {
          case 'upi':
            return 'UPI';
          case 'card':
            return 'Card';
          case 'wallet':
            return 'Wallet';
          case 'cod':
            return 'Cash on Delivery';
        }
      }
      final ps = order?.paymentStatus;
      if (ps == 'paid') return 'Paid';
      if (ps == 'pending') return 'Pending';
      return 'Prepaid / Pay on delivery';
    }

    // Group products by id for qty + line totals.
    final grouped = <int, _Line>{};
    for (final p in products) {
      final existing = grouped[p.id];
      if (existing == null) {
        grouped[p.id] = _Line(product: p, qty: 1);
      } else {
        grouped[p.id] = _Line(product: p, qty: existing.qty + 1);
      }
    }
    final lines = grouped.values.toList();

    return ListView(
      padding: EdgeInsets.fromLTRB(context.padX, 8, context.padX, 24),
      children: [
        _card(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'OXRO',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: OxroColors.primary,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Food Delivery Invoice',
                style: TextStyle(fontSize: 12, color: OxroColors.muted),
              ),
              const SizedBox(height: 12),
              _kv('Order ID', widget.orderId),
              _kv('Kitchen', order?.kitchenName ?? '-'),
              if (instructions != null) _kv('Note', instructions),
              if (cutleryOptIn != null)
                _kv('Cutlery', cutleryOptIn ? 'Opted in' : 'Not requested'),
              _kv('Date', order?.date ?? '—'),
              _kv('Payment', paymentLabel()),
              _kv('Config version', 'v$cfgVersion'),
            ],
          ),
        ),
        if (widget.showRating && order?.status == OrderStatus.delivered) ...[
          SizedBox(height: context.rs(12)),
          _rateCard(context, order!),
        ],
        SizedBox(height: context.rs(12)),
        _card(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'DELIVERED TO',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: OxroColors.muted,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              if (addrSnapshot != null)
                Text(
                  '${addrSnapshot['name'] ?? ''} · ${addrSnapshot['phone'] ?? ''}\n'
                  '${addrSnapshot['line'] ?? ''}, ${addrSnapshot['city'] ?? ''} - ${addrSnapshot['pin'] ?? ''}'
                  '${(addrSnapshot['state'] as String?)?.isNotEmpty == true ? ', ${addrSnapshot['state']}' : ''}'
                  '${(addrSnapshot['landmark'] as String?)?.isNotEmpty == true ? '\nLandmark: ${addrSnapshot['landmark']}' : ''}',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: OxroColors.charcoal,
                  ),
                )
              else
                Text(
                  addr == null
                      ? 'No address on file'
                      : '${addr.name} · ${addr.phone}\n'
                            '${addr.line}, ${addr.city} - ${addr.pin}'
                            '${addr.state != null && addr.state!.isNotEmpty ? ', ${addr.state}' : ''}'
                            '${addr.landmark != null && addr.landmark!.isNotEmpty ? '\nLandmark: ${addr.landmark}' : ''}',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: OxroColors.charcoal,
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: context.rs(12)),
        _card(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ITEMS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: OxroColors.muted,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 8),
              if (lines.isEmpty)
                const Text(
                  'Itemised lines unavailable',
                  style: TextStyle(fontSize: 13, color: OxroColors.muted),
                )
              else
                for (final l in lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        if (l.product.imageUrl != null &&
                            l.product.imageUrl!.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              l.product.imageUrl!,
                              width: 40,
                              height: 40,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 40,
                                height: 40,
                                color: OxroColors.pageBg,
                                child: Icon(l.product.icon, size: 20),
                              ),
                            ),
                          )
                        else
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: OxroColors.pageBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(l.product.icon, size: 20),
                          ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.product.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: OxroColors.charcoal,
                                ),
                              ),
                              Text(
                                'x${l.qty}  ·  ${Product.inr(l.product.price)} each',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: OxroColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          Product.inr(l.product.price * l.qty),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        SizedBox(height: context.rs(12)),
        _card(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PAYMENT SUMMARY',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: OxroColors.muted,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 10),
              if (bill == null)
                _row(
                  'Items Total',
                  Money.inr(products.fold<int>(0, (s, p) => s + p.price) * 100),
                )
              else ...[
                _row('Item total', Money.inr(bill.itemSubtotalPaise)),
                if (bill.packagingPaise > 0)
                  _row('Restaurant packaging', Money.inr(bill.packagingPaise)),
                _row(
                  'Delivery fee',
                  bill.deliveryPaise == 0
                      ? 'FREE'
                      : Money.inr(bill.deliveryPaise),
                ),
                if (bill.smallCartFeePaise > 0)
                  _row('Small cart fee', Money.inr(bill.smallCartFeePaise)),
                _row(
                  'Platform fee',
                  bill.platformFeePaise == 0
                      ? 'FREE'
                      : Money.inr(bill.platformFeePaise),
                ),
                if (bill.tipPaise > 0)
                  _row(
                    'Delivery tip (100% to rider)',
                    Money.inr(bill.tipPaise),
                  ),
                if (bill.donationPaise > 0)
                  _row(
                    'OXRO Foundation donation',
                    Money.inr(bill.donationPaise),
                  ),
                if (bill.discountPaise > 0)
                  _row('Discount', '-${Money.inr(bill.discountPaise)}'),
                const Padding(
                  padding: EdgeInsets.only(top: 2, bottom: 6),
                  child: Text(
                    'Taxes included in item prices (GST).',
                    style: TextStyle(fontSize: 11, color: OxroColors.muted),
                  ),
                ),
              ],
              const Divider(height: 20),
              Row(
                children: [
                  const Text(
                    'Grand Total',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  const Spacer(),
                  Text(
                    Money.inr(
                      order?.payablePaise ??
                          products.fold<int>(0, (s, p) => s + p.price) * 100,
                    ),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: OxroColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: context.rs(16)),
        Row(
          children: [
            Expanded(
              child: PressScale(
                key: const ValueKey('invoice_download'),
                onTap: _downloading ? null : _download,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: OxroColors.primary),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _downloading ? 'Downloading…' : 'Download Invoice',
                    style: const TextStyle(
                      color: OxroColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PressScale(
                key: const ValueKey('invoice_share'),
                onTap: _sharing ? null : _share,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    color: OxroColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _sharing ? 'Sharing…' : 'Share Invoice',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Center(
          child: Text(
            'Prices are frozen at order time. Rates may change later.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: OxroColors.muted),
          ),
        ),
      ],
    );
  }

  Widget _rateCard(BuildContext context, MockOrder order) {
    return _card(
      context,
      ListenableBuilder(
        listenable: OrderRatingStore.instance,
        builder: (context, _) {
          final store = OrderRatingStore.instance;
          final ratedPartner = store.hasPartnerRated(order.id);
          final ratedRestaurant = store.hasRestaurantRated(order.id);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Rate your order',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: OxroColors.charcoal,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Your feedback helps the partner and the kitchen improve.',
                style: TextStyle(fontSize: 12, color: OxroColors.muted),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: ValueKey('order_rate_partner_${order.id}'),
                onPressed: () => pushScreen(
                  context,
                  RateDeliveryPartnerScreen(
                    orderId: order.id,
                    restaurantId: order.restaurantId,
                    restaurantName: order.kitchenName,
                  ),
                ),
                icon: const Icon(Icons.two_wheeler_rounded, size: 17),
                label: Text(
                  ratedPartner ? 'Partner rated ★' : 'Rate delivery partner',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ratedPartner
                      ? OxroColors.green
                      : OxroColors.primary,
                  side: BorderSide(
                    color: ratedPartner ? OxroColors.green : OxroColors.primary,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: ValueKey('order_rate_restaurant_${order.id}'),
                onPressed: () => pushScreen(
                  context,
                  RateRestaurantScreen(
                    orderId: order.id,
                    restaurantId: order.restaurantId,
                    restaurantName: order.kitchenName,
                    imageUrl: RestaurantRepo.byId(
                      order.restaurantId ?? '',
                    )?.imageUrl,
                    products: order.products,
                  ),
                ),
                icon: const Icon(Icons.restaurant_rounded, size: 17),
                label: Text(
                  ratedRestaurant ? 'Restaurant rated ★' : 'Rate restaurant',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ratedRestaurant
                      ? OxroColors.green
                      : OxroColors.primary,
                  side: BorderSide(
                    color: ratedRestaurant
                        ? OxroColors.green
                        : OxroColors.primary,
                  ),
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

  Widget _card(BuildContext context, Widget child) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(context.rs(14)),
    decoration: BoxDecoration(
      color: OxroColors.pageBg,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: OxroColors.border),
    ),
    child: child,
  );

  Widget _kv(String k, String v) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(
            k,
            style: const TextStyle(fontSize: 12, color: OxroColors.muted),
          ),
        ),
        Expanded(
          child: Text(
            v,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: OxroColors.charcoal,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: OxroColors.muted),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: OxroColors.charcoal,
          ),
        ),
      ],
    ),
  );
}

class _Line {
  const _Line({required this.product, required this.qty});
  final Product product;
  final int qty;
}
