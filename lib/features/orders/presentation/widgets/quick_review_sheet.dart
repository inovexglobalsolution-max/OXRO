import 'package:flutter/material.dart';

import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/food_image.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/order_rating.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/presentation/widgets/rating_palette.dart';

const _amber = Color(0xFFF59E0B);
const _amberDeep = Color(0xFFB45309);
const _amberPale = Color(0xFFFFF7ED);
const _starIdle = Color(0xFFCBD5E1);
const _ink = Color(0xFF111827);
const _muted = Color(0xFF64748B);

const _sentiments = <int, String>{
  1: 'Disappointing',
  2: 'Could be better',
  3: 'Good & Tasty',
  4: 'Superb & Delicious!',
  5: 'Extraordinary! Loved it!',
};

const _compliments = <String>[
  'Piping Hot',
  'Authentic Taste',
  'Good Portion',
  'Perfect Spices',
];

String _slug(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');

/// Five amber stars used on cards; tapping transfers the rating to the sheet.
class ReviewStarRow extends StatelessWidget {
  const ReviewStarRow({
    super.key,
    required this.keyPrefix,
    required this.stars,
    required this.onTap,
    this.size = 22,
  });

  final String keyPrefix;
  final int stars;
  final ValueChanged<int> onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            key: ValueKey('${keyPrefix}_$i'),
            onTap: () => onTap(i),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Icon(
                i <= stars ? Icons.star_rounded : Icons.star_border_rounded,
                size: size,
                color: i <= stars ? _amber : _starIdle,
              ),
            ),
          ),
      ],
    );
  }
}

Future<OrderRating?> showQuickReviewSheet(
  BuildContext context, {
  required String orderId,
  String? restaurantId,
  String restaurantName = '',
  String? partnerId,
  String partnerName = '',
  String? imageUrl,
  List<Product> products = const [],
  int initialStars = 5,
}) {
  return showModalBottomSheet<OrderRating>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x99000000),
    builder: (ctx) => _QuickReviewSheet(
      orderId: orderId,
      restaurantId: restaurantId,
      restaurantName: restaurantName,
      partnerId: partnerId,
      partnerName: partnerName,
      imageUrl: imageUrl,
      products: products,
      initialStars: initialStars,
    ),
  );
}

class _QuickReviewSheet extends StatefulWidget {
  const _QuickReviewSheet({
    required this.orderId,
    required this.restaurantId,
    required this.restaurantName,
    required this.partnerId,
    required this.partnerName,
    required this.imageUrl,
    required this.products,
    required this.initialStars,
  });

  final String orderId;
  final String? restaurantId;
  final String restaurantName;
  final String? partnerId;
  final String partnerName;
  final String? imageUrl;
  final List<Product> products;
  final int initialStars;

  @override
  State<_QuickReviewSheet> createState() => _QuickReviewSheetState();
}

class _QuickReviewSheetState extends State<_QuickReviewSheet> {
  late int _foodStars = widget.initialStars.clamp(1, 5);
  int _riderStars = 5;
  final Set<String> _complimentsPicked = {'Piping Hot', 'Authentic Taste'};
  bool _saving = false;

  String get _kitchen =>
      widget.restaurantName.isEmpty ? 'Restaurant' : widget.restaurantName;

  String get _partner =>
      widget.partnerName.trim().isEmpty ? 'Rajesh Kumar' : widget.partnerName;

  String get _dish =>
      widget.products.isEmpty ? 'Your order' : widget.products.first.name;

  Widget _stars({
    required String keyPrefix,
    required int value,
    required ValueChanged<int> onTap,
    required double size,
  }) {
    return ReviewStarRow(
      keyPrefix: keyPrefix,
      stars: value,
      size: size,
      onTap: (i) => setState(() => onTap(i)),
    );
  }

  Widget _chip({
    required String key,
    required String label,
    required bool picked,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: ValueKey(key),
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: picked ? RatingPalette.primaryContainer : Colors.white,
          border: Border.all(
            color: picked
                ? RatingPalette.primaryContainer
                : const Color(0xFFFED7AA),
          ),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: picked ? Colors.white : _muted,
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);

    final store = OrderRatingStore.instance;
    final saved = await store.submitPartner(
      orderId: widget.orderId,
      stars: _riderStars,
      tags: _complimentsPicked.toList(),
      note: '',
      partnerId: widget.partnerId,
      partnerName: _partner,
      restaurantId: widget.restaurantId,
      restaurantName: _kitchen,
    );
    await store.submitRestaurant(
      orderId: widget.orderId,
      stars: _foodStars,
      tags: _complimentsPicked.toList(),
      note: '',
      restaurantId: widget.restaurantId,
      restaurantName: _kitchen,
      partnerId: widget.partnerId,
      partnerName: _partner,
      dishStars: const {},
      photoPaths: const [],
    );
    if (!mounted) return;
    Navigator.of(context).pop(saved);
    showOxroSnack(context, 'Thanks for your feedback!');
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final sheetWidth = context.maxContentW < screen.width
        ? context.maxContentW
        : screen.width;
    return Container(
      key: const ValueKey('quick_review_sheet'),
      constraints: BoxConstraints.tightFor(
        width: sheetWidth,
        height: screen.height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 48,
              height: 6,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              key: const ValueKey('quick_review_transfer_pill'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                border: Border.all(color: const Color(0xFFFED7AA)),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: Colors.green,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Rating transferred from card: ★ $_foodStars',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _amberDeep,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Quick Order Feedback',
                          style: TextStyle(
                            fontFamily: 'Epilogue',
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$_kitchen · $_dish',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 12,
                            color: _muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    key: const ValueKey('quick_review_close'),
                    onTap: () => Navigator.of(context).pop(),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFF1F5F9),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: _muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_amberPale, Colors.white],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(color: const Color(0xFFFFEDD5)),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'HOW WAS THE FOOD TASTE?',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: RatingPalette.primary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _stars(
                            keyPrefix: 'quick_review_food_star',
                            value: _foodStars,
                            size: 32,
                            onTap: (v) => _foodStars = v,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _sentiments[_foodStars] ?? '',
                            key: const ValueKey('quick_review_sentiment'),
                            style: const TextStyle(
                              fontFamily: 'Epilogue',
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: RatingPalette.primary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final tag in _compliments)
                                _chip(
                                  key: 'quick_review_compliment_${_slug(tag)}',
                                  label: tag,
                                  picked: _complimentsPicked.contains(tag),
                                  onTap: () => setState(() {
                                    if (_complimentsPicked.contains(tag)) {
                                      _complimentsPicked.remove(tag);
                                    } else {
                                      _complimentsPicked.add(tag);
                                    }
                                  }),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(0xFFD1FAE5),
                                ),
                                child: Center(
                                  child: Text(
                                    _partner.isEmpty
                                        ? 'RK'
                                        : _partner
                                              .trim()
                                              .split(RegExp(r'\s+'))
                                              .map((w) => w[0])
                                              .take(2)
                                              .join(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: RatingPalette.onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _partner,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: _ink,
                                      ),
                                    ),
                                    const Text(
                                      '★ 4.9 · On-time contactless delivery',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: _muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _stars(
                                keyPrefix: 'quick_review_rider_star',
                                value: _riderStars,
                                size: 18,
                                onTap: (v) => _riderStars = v,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (widget.imageUrl != null || widget.products.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: FoodImage(
                          imageUrl:
                              widget.imageUrl ?? widget.products.first.imageUrl,
                          colors: const [
                            RatingPalette.primary,
                            RatingPalette.primaryContainer,
                          ],
                          icon: Icons.restaurant_rounded,
                          width: 48,
                          height: 48,
                          radius: 12,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton(
                  key: const ValueKey('quick_review_submit'),
                  onPressed: _saving ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: RatingPalette.primaryContainer,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          'Submit Review',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
