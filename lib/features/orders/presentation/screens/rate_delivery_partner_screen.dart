import 'package:flutter/material.dart';

import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/data/tip_payment.dart';
import 'package:oxro/features/orders/presentation/screens/rate_restaurant_screen.dart';
import 'package:oxro/features/orders/presentation/widgets/rating_controls.dart';
import 'package:oxro/features/orders/presentation/widgets/rating_palette.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';
import 'package:oxro/app/router/oxro_routes.dart';

const _partnerTags = <(String, IconData)>[
  ('Super Fast 🚀', Icons.rocket_launch_outlined),
  ('Polite & Courteous 😊', Icons.sentiment_satisfied_alt_outlined),
  ('Followed Delivery Instructions 📍', Icons.checklist_rtl_rounded),
  ('Handled with Care 🛵', Icons.two_wheeler_rounded),
  ('Contactless Handover 🛡️', Icons.contactless_rounded),
];

const _tipPresets = <(int, String)>[(20, 'Chai'), (30, 'Hero'), (50, 'Feast')];

const _reactions = <int, String>{
  1: '😞 Needs Improvement',
  2: '😐 Fair Service',
  3: '🙂 Good Delivery',
  4: '😃 Great & Punctual!',
  5: '⚡ Exceptional & Swift!',
};

/// Stitch "Rate Delivery Partner" — Step 1 of 2.
class RateDeliveryPartnerScreen extends StatefulWidget {
  const RateDeliveryPartnerScreen({
    super.key,
    required this.orderId,
    this.partnerId,
    this.partnerName,
    this.partnerPhotoUrl,
    this.partnerRating,
    this.restaurantId,
    this.restaurantName,
  });

  final String orderId;
  final String? partnerId;
  final String? partnerName;
  final String? partnerPhotoUrl;
  final double? partnerRating;
  final String? restaurantId;
  final String? restaurantName;

  @override
  State<RateDeliveryPartnerScreen> createState() =>
      _RateDeliveryPartnerScreenState();
}

class _RateDeliveryPartnerScreenState extends State<RateDeliveryPartnerScreen> {
  int _stars = 5;
  final _tags = <String>{'Super Fast 🚀', 'Followed Delivery Instructions 📍'};
  final _noteCtrl = TextEditingController();
  int _tipRupees = 30;
  TipPaymentResult? _tipResult;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _customTip() async {
    final ctrl = TextEditingController();
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('rate_tip_custom_dialog'),
        backgroundColor: RatingPalette.surfaceLowest,
        title: const Text('Custom tip', style: RatingPalette.headline),
        content: TextField(
          key: const ValueKey('rate_tip_custom_field'),
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Amount in rupees (1 - 2000)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('rate_tip_custom_apply'),
            onPressed: () {
              final amount = int.tryParse(ctrl.text.trim());
              if (amount != null && amount >= 1 && amount <= 2000) {
                Navigator.pop(ctx, amount);
              }
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (value != null && mounted) {
      setState(() {
        _tipRupees = value;
        _tipResult = null;
      });
    }
  }

  Future<void> _payTip() async {
    if (_tipRupees <= 0 || _tipResult != null) return;
    if (!mounted) return;
    final result = await TipPaymentFlow.pay(
      context,
      orderId: widget.orderId,
      amountPaise: _tipRupees * 100,
    );
    if (result != null && mounted) setState(() => _tipResult = result);
  }

  Future<void> _submit() async {
    if (_stars == 0) {
      showOxroSnack(context, 'Please select a star rating');
      return;
    }
    final order = OrderStore.instance.byId(widget.orderId);
    await OrderRatingStore.instance.submitPartner(
      orderId: widget.orderId,
      stars: _stars,
      tags: _tags.toList(),
      note: _noteCtrl.text,
      partnerId: widget.partnerId,
      partnerName: widget.partnerName ?? '',
      restaurantId: widget.restaurantId ?? order?.restaurantId,
      restaurantName: widget.restaurantName ?? order?.kitchenName ?? '',
      tipPaise: _tipResult?.amountPaise ?? 0,
      tipUtr: _tipResult?.utr ?? '',
      tipStatus: _tipResult?.status ?? '',
    );
    if (!mounted) return;
    showOxroSnack(context, 'Delivery rated — now rate the food');
    pushScreen(
      context,
      RateRestaurantScreen(
        orderId: widget.orderId,
        restaurantId: widget.restaurantId ?? order?.restaurantId,
        restaurantName: widget.restaurantName ?? order?.kitchenName,
        imageUrl: RestaurantRepo.byId(widget.restaurantId ?? '')?.imageUrl,
        products: order?.products ?? const [],
      ),
    );
  }

  Widget _card(BuildContext context, Widget child, {EdgeInsets? padding}) =>
      Container(
        padding: padding ?? EdgeInsets.all(context.rs(16)),
        decoration: BoxDecoration(
          color: RatingPalette.surfaceLowest,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: const Color(0x0A1E293B),
              blurRadius: 12,
              offset: Offset(0, context.rs(4)),
            ),
          ],
        ),
        child: child,
      );

  Widget _pill(String label, {required Color bg, required Color fg}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(label, style: RatingPalette.labelSm.copyWith(color: fg)),
      );

  @override
  Widget build(BuildContext context) {
    final order = OrderStore.instance.byId(widget.orderId);
    final name = (widget.partnerName?.trim().isNotEmpty ?? false)
        ? widget.partnerName!.trim()
        : 'Rajesh Kumar';
    final firstName = name.split(' ').first;
    final existing = OrderRatingStore.instance.forOrder(widget.orderId);
    final already = existing?.hasPartnerRating ?? false;
    final url = widget.partnerPhotoUrl?.trim();
    final reaction = _reactions[_stars] ?? 'Tap a star to rate';

    return Scaffold(
      key: const ValueKey('rate_partner_screen'),
      backgroundColor: RatingPalette.surface,
      appBar: AppBar(
        backgroundColor: RatingPalette.surface,
        elevation: 0,
        leading: IconButton(
          key: const ValueKey('rate_partner_close'),
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.close_rounded,
            size: 24,
            color: RatingPalette.onSurface,
          ),
        ),
        title: const Text(
          'Rate Delivery Partner',
          style: RatingPalette.headline,
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: RatingPalette.primary,
              child: const Icon(
                Icons.person_rounded,
                size: 18,
                color: RatingPalette.onPrimary,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: RatingPalette.surface.withValues(alpha: 0.95),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F1E293B),
              blurRadius: 18,
              offset: Offset(0, -8),
            ),
          ],
        ),
        padding: EdgeInsets.fromLTRB(context.padX, 12, context.padX, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                key: const ValueKey('rate_partner_submit'),
                onPressed: already ? null : _submit,
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  backgroundColor: RatingPalette.primaryContainer,
                  foregroundColor: RatingPalette.onPrimary,
                ),
                child: Ink(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        RatingPalette.primary,
                        RatingPalette.primaryContainer,
                      ],
                    ),
                    borderRadius: BorderRadius.all(Radius.circular(999)),
                  ),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          already
                              ? 'Delivery rated'
                              : 'Next: Rate Food & Dishes',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.02,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Skip delivery rating',
                style: RatingPalette.label,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        key: const ValueKey('rate_partner_scroll'),
        padding: EdgeInsets.fromLTRB(context.padX, 16, context.padX, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'STEP 1 OF 2',
                  style: RatingPalette.labelSm.copyWith(
                    color: RatingPalette.primary,
                  ),
                ),
                const Spacer(),
                Text(
                  'Next: Food & Kitchen',
                  style: RatingPalette.labelSm.copyWith(
                    color: RatingPalette.onSurfaceVariant,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text(
                  'Delivery Experience',
                  style: RatingPalette.headline,
                ),
                const Spacer(),
                Text(
                  '50% Completed',
                  style: RatingPalette.label.copyWith(
                    color: RatingPalette.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 6,
                child: Row(
                  children: [
                    Expanded(
                      child: Container(color: RatingPalette.primaryContainer),
                    ),
                    Expanded(
                      child: Container(color: RatingPalette.surfaceContainer),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: RatingPalette.surfaceLow,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.receipt_long_rounded,
                    size: 18,
                    color: RatingPalette.primary,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Order #${widget.orderId}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RatingPalette.label.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    order?.date ?? '15 mins ago',
                    style: RatingPalette.bodySm,
                  ),
                  const SizedBox(width: 8),
                  _pill(
                    'Piping Hot',
                    bg: RatingPalette.primaryFixed,
                    fg: RatingPalette.onPrimaryFixed,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _card(
              context,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        key: const ValueKey('rate_partner_avatar'),
                        radius: context.rs(32),
                        backgroundColor: RatingPalette.surfaceContainer,
                        backgroundImage: url != null && url.isNotEmpty
                            ? NetworkImage(url)
                            : null,
                        child: url == null || url.isEmpty
                            ? const Icon(
                                Icons.delivery_dining_rounded,
                                size: 28,
                                color: RatingPalette.primary,
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    name,
                                    key: const ValueKey('rate_partner_name'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: RatingPalette.headline,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _pill(
                                  'EV Pilot',
                                  bg: RatingPalette.secondaryContainer,
                                  fg: RatingPalette.onSecondaryContainer,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${(widget.partnerRating ?? 4.9).toStringAsFixed(1)} '
                              '• 840+ timely runs '
                              '• Sanitized',
                              style: RatingPalette.bodySm,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (already)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        key: const ValueKey('rate_partner_rated'),
                        'You rated ${existing!.partnerStars} stars — thanks!',
                        style: RatingPalette.label.copyWith(
                          color: RatingPalette.secondary,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: RatingPalette.surfaceLow,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Text(
                          "How was $firstName's delivery?",
                          style: RatingPalette.label.copyWith(fontSize: 14),
                        ),
                        const SizedBox(height: 8),
                        _pill(
                          reaction,
                          bg: RatingPalette.primaryFixed,
                          fg: RatingPalette.onPrimaryFixed,
                        ),
                        const SizedBox(height: 8),
                        StarRow(
                          keyPrefix: 'rate_partner_star',
                          value: _stars,
                          size: 34,
                          color: RatingPalette.tertiary,
                          onChanged: (v) => setState(() => _stars = v),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _card(
              context,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'What made it great?',
                    style: RatingPalette.label.copyWith(
                      color: RatingPalette.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (label, icon) in _partnerTags)
                        GestureDetector(
                          key: ValueKey(
                            'rate_partner_tag_${TagChips.slug(label)}',
                          ),
                          onTap: () => setState(() {
                            if (!_tags.add(label)) _tags.remove(label);
                          }),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _tags.contains(label)
                                  ? RatingPalette.primaryFixed
                                  : RatingPalette.surfaceContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _tags.contains(label) ? Icons.check : icon,
                                  size: 16,
                                  color: _tags.contains(label)
                                      ? RatingPalette.onPrimaryFixed
                                      : RatingPalette.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  label,
                                  style: RatingPalette.label.copyWith(
                                    color: _tags.contains(label)
                                        ? RatingPalette.onPrimaryFixed
                                        : RatingPalette.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _card(
              context,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Add a tip for $firstName',
                              style: RatingPalette.headline,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              '100% directly credited to his verified wallet',
                              style: RatingPalette.bodySm,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: RatingPalette.secondaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.volunteer_activism_rounded,
                          size: 18,
                          color: RatingPalette.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    key: const ValueKey('rate_tip_grid'),
                    crossAxisCount: 4,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.92,
                    children: [
                      for (final (amount, sub) in _tipPresets)
                        _tipTile(amount, '₹$amount', sub),
                      GestureDetector(
                        key: const ValueKey('rate_tip_custom'),
                        onTap: _customTip,
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          decoration: BoxDecoration(
                            color:
                                _tipRupees > 0 &&
                                    _tipPresets.every((e) => e.$1 != _tipRupees)
                                ? RatingPalette.primaryContainer
                                : RatingPalette.surfaceContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.edit_rounded, size: 20),
                              const SizedBox(height: 4),
                              Text('Custom', style: RatingPalette.label),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    key: const ValueKey('rate_tip_pay'),
                    onTap: _payTip,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: const BoxDecoration(
                        color: RatingPalette.secondaryContainer,
                        borderRadius: BorderRadius.all(Radius.circular(999)),
                      ),
                      child: Center(
                        child: Text(
                          _tipResult != null
                              ? '${_tipResult!.amountPaise / 100} added to rider payout'
                              : _tipRupees > 0
                              ? '₹$_tipRupees added to rider payout'
                              : 'Tap an amount to add a tip',
                          style: RatingPalette.label.copyWith(
                            color: RatingPalette.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_tipResult != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        key: const ValueKey('rate_tip_paid'),
                        'UTR ${_tipResult!.utr} · ${_tipResult!.status.replaceAll('_', ' ')}',
                        style: RatingPalette.labelSm.copyWith(
                          color: RatingPalette.onSurfaceVariant,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _card(
              context,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 18,
                        color: RatingPalette.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Leave a note for $firstName',
                        style: RatingPalette.label.copyWith(fontSize: 14),
                      ),
                      const Spacer(),
                      Text(
                        'Optional',
                        style: RatingPalette.labelSm.copyWith(
                          color: RatingPalette.onSurfaceVariant,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('rate_partner_note'),
                    controller: _noteCtrl,
                    maxLines: 3,
                    maxLength: 150,
                    decoration: const InputDecoration(
                      hintText: 'Say thanks or leave a kind note...',
                      filled: true,
                      fillColor: RatingPalette.surfaceLow,
                      border: OutlineInputBorder(borderSide: BorderSide.none),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tipTile(int amount, String title, String sub) {
    final selected = _tipRupees == amount;
    return GestureDetector(
      key: ValueKey('rate_tip_$amount'),
      onTap: () => setState(() {
        _tipRupees = amount;
        _tipResult = null;
      }),
      behavior: HitTestBehavior.opaque,
      child: Transform.scale(
        scale: selected ? 1.03 : 1,
        child: Container(
          decoration: BoxDecoration(
            color: selected
                ? RatingPalette.primaryContainer
                : RatingPalette.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x331E293B),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                style: RatingPalette.headline.copyWith(
                  color: selected ? Colors.white : RatingPalette.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sub,
                style: RatingPalette.labelSm.copyWith(
                  color: selected
                      ? Colors.white
                      : RatingPalette.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
