import 'package:flutter/material.dart';

import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/orders/presentation/screens/order_delivered_rating_screen.dart';

const _primary = Color(0xFF002E69);
const _ink = Color(0xFF261814);
const _muted = Color(0xFF59413A);
const _outline = Color(0xFF8D7168);
const _border = Color(0xFFE1BFB5);
const _low = Color(0xFFFFF1ED);
const _pink = Color(0xFFFFDBD0);
const _gold = Color(0xFFF59E0B);
const _success = Color(0xFF15803D);
const _speed = Duration(milliseconds: 120);

TextStyle _style(
  double size, {
  Color color = _ink,
  FontWeight weight = FontWeight.w400,
  double? height,
}) =>
    TextStyle(fontSize: size, color: color, fontWeight: weight, height: height);

/// Supply the real order fields when the delivery status becomes completed.
class CompletedDelivery {
  const CompletedDelivery({
    required this.orderId,
    required this.restaurant,
    required this.dish,
    required this.partnerName,
    required this.partnerShortName,
    required this.partnerRating,
    required this.deliveryCountLabel,
    required this.elapsedLabel,
    required this.deliveryTimeLabel,
    required this.onTime,
    this.avatar = const AssetImage('assets/partner/arjun.png'),
  });

  final String orderId;
  final String restaurant;
  final String dish;
  final String partnerName;
  final String partnerShortName;
  final String partnerRating;
  final String deliveryCountLabel;
  final String elapsedLabel;
  final String deliveryTimeLabel;
  final bool onTime;
  final ImageProvider avatar;
}

class DeliveryFeedback {
  DeliveryFeedback({
    required this.orderId,
    required this.stars,
    required Iterable<String> compliments,
    required this.note,
    this.restaurant = false,
  }) : compliments = List.unmodifiable(compliments);

  final String orderId;
  final String note;
  final int stars;
  final List<String> compliments;
  final bool restaurant;

  Map<String, Object> toJson() => {
    'order_id': orderId,
    'rating': stars,
    'compliments': compliments,
    'note': note,
    'kind': restaurant ? 'restaurant' : 'delivery',
  };
}

typedef SaveDeliveryRating = Future<void> Function(DeliveryFeedback feedback);

enum RatingStep { delivery, restaurant }

/// Wraps the existing home body. No page replacement.
/// completedOrder == null hides the reminder. A new order ID resets it.
class DeliveryRatingOverlay extends StatefulWidget {
  const DeliveryRatingOverlay({
    super.key,
    required this.child,
    required this.completedOrder,
    this.bottomOffset = 12,
    this.onSubmit,
    this.onDismiss,
    this.onRated,
  });

  final Widget child;
  final CompletedDelivery? completedOrder;
  final double bottomOffset;
  final SaveDeliveryRating? onSubmit;
  final ValueChanged<String>? onDismiss;
  final ValueChanged<DeliveryFeedback>? onRated;

  @override
  State<DeliveryRatingOverlay> createState() => _DeliveryRatingOverlayState();
}

class _DeliveryRatingOverlayState extends State<DeliveryRatingOverlay> {
  final _dismissed = <String>{};
  final _ratings = <String, DeliveryFeedback>{};
  final _draftStars = <String, int>{};
  bool _sheetOpen = false;

  Future<void> _open(
    CompletedDelivery order,
    int stars, {
    bool restaurant = false,
  }) async {
    if (_sheetOpen) return;
    setState(() => _sheetOpen = true);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => OrderDeliveredRatingScreen(
            orderId: order.orderId,
            restaurantName: order.restaurant,
            dish: order.dish,
            partnerName: order.partnerName,
            partnerShortName: order.partnerShortName,
            partnerScore: order.partnerRating,
            deliveryCountLabel: order.deliveryCountLabel,
            time: order.deliveryTimeLabel,
            addressSnapshot: AddressStore.instance.address?.toOrderSnapshot(),
            flow: OrderRatingFlow.delivery,
            initialStep: restaurant
                ? OrderRatingStep.restaurant
                : OrderRatingStep.delivery,
            initialFoodStars: stars,
            onSubmit: (value, isRestaurant) async {
              final feedback = DeliveryFeedback(
                orderId: order.orderId,
                stars: value,
                compliments: const [],
                note: '',
                restaurant: isRestaurant,
              );
              if (widget.onSubmit != null) {
                await widget.onSubmit!(feedback);
              }
            },
            onSaved: (result) {
              if (!mounted) return;
              final feedback = DeliveryFeedback(
                orderId: result.orderId,
                stars: result.stars,
                compliments: result.tags,
                note: '',
                restaurant: result.restaurant,
              );
              setState(() {
                _ratings[order.orderId] = feedback;
                _draftStars[order.orderId] = feedback.stars;
              });
              widget.onRated?.call(feedback);
            },
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _sheetOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.completedOrder;
    final visible = order != null && !_dismissed.contains(order.orderId);
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        Positioned(
          left: 12,
          right: 12,
          bottom: widget.bottomOffset,
          child: SafeArea(
            top: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position:
                          Tween<Offset>(
                            begin: const Offset(0, 0.16),
                            end: Offset.zero,
                          ).animate(
                            CurvedAnimation(
                              parent: animation,
                              curve: Curves.easeOutCubic,
                            ),
                          ),
                      child: child,
                    ),
                  ),
                  child: visible
                      ? CompactDeliveryRatingCard(
                          key: ValueKey(order.orderId),
                          order: order,
                          rating:
                              _draftStars[order.orderId] ??
                              _ratings[order.orderId]?.stars ??
                              4,
                          submitted: _ratings[order.orderId],
                          onStar: (n) {
                            setState(() => _draftStars[order.orderId] = n);
                            _open(order, n);
                          },
                          onOpen: () => _open(
                            order,
                            _draftStars[order.orderId] ??
                                _ratings[order.orderId]?.stars ??
                                4,
                            restaurant:
                                _ratings[order.orderId]?.restaurant ?? false,
                          ),
                          onDismiss: () {
                            setState(() => _dismissed.add(order.orderId));
                            widget.onDismiss?.call(order.orderId);
                          },
                        )
                      : const SizedBox.shrink(key: ValueKey('hidden')),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.order, this.scooter = false});

  final CompletedDelivery order;
  final bool scooter;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 64,
    height: 64,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 64,
          height: 64,
          padding: const EdgeInsets.all(2),
          decoration: const BoxDecoration(color: _pink, shape: BoxShape.circle),
          child: ClipOval(
            child: Image(
              image: order.avatar,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const ColoredBox(
                color: _low,
                child: Icon(Icons.person_outline, color: _primary, size: 32),
              ),
            ),
          ),
        ),
        if (scooter)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: _border),
              ),
              child: const Icon(Icons.two_wheeler, color: _primary, size: 13),
            ),
          ),
      ],
    ),
  );
}

class _Close extends StatelessWidget {
  const _Close({required this.onTap, required this.label});

  final VoidCallback? onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Material(
      color: _low,
      shape: const CircleBorder(side: BorderSide(color: _border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox(
          width: 32,
          height: 32,
          child: Icon(Icons.close, size: 16, color: _muted),
        ),
      ),
    ),
  );
}

class _Stars extends StatelessWidget {
  const _Stars({
    required this.rating,
    required this.onChange,
    required this.keyPrefix,
    this.large = false,
  });

  final int rating;
  final ValueChanged<int>? onChange;
  final String keyPrefix;
  final bool large;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: List.generate(
      5,
      (i) => Padding(
        padding: EdgeInsets.only(right: i == 4 ? 0 : (large ? 8 : 4)),
        child: _StarButton(
          value: i + 1,
          filled: i < rating,
          size: large ? 28 : 18,
          padding: large ? 5 : 1,
          onTap: onChange == null ? null : () => onChange!(i + 1),
          keyPrefix: keyPrefix,
        ),
      ),
    ),
  );
}

class _StarButton extends StatefulWidget {
  const _StarButton({
    required this.value,
    required this.filled,
    required this.size,
    required this.padding,
    required this.onTap,
    required this.keyPrefix,
  });

  final int value;
  final bool filled;
  final double size;
  final double padding;
  final VoidCallback? onTap;
  final String keyPrefix;

  @override
  State<_StarButton> createState() => _StarButtonState();
}

class _StarButtonState extends State<_StarButton> {
  bool down = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: widget.filled,
    label: '${widget.value} star rating',
    child: GestureDetector(
      key: ValueKey('${widget.keyPrefix}_${widget.value}'),
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: widget.onTap == null
          ? null
          : (_) => setState(() => down = true),
      onTapUp: (_) => setState(() => down = false),
      onTapCancel: () => setState(() => down = false),
      child: AnimatedScale(
        scale: down ? 0.9 : 1,
        duration: _speed,
        child: Padding(
          padding: EdgeInsets.all(widget.padding),
          child: Icon(
            widget.filled ? Icons.star_rounded : Icons.star_border_rounded,
            size: widget.size,
            color: widget.filled ? _gold : _outline,
          ),
        ),
      ),
    ),
  );
}

/// Compact reminder shown above the bottom navigation on Home.
class CompactDeliveryRatingCard extends StatelessWidget {
  const CompactDeliveryRatingCard({
    super.key,
    required this.order,
    required this.rating,
    required this.onStar,
    required this.onOpen,
    required this.onDismiss,
    this.submitted,
  });

  final CompletedDelivery order;
  final int rating;
  final ValueChanged<int> onStar;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;
  final DeliveryFeedback? submitted;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Container(
      key: const ValueKey('delivery_rating_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x19261814),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _low,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: _border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          color: _success,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox(width: 8, height: 8),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Rate Delivery • ${order.elapsedLabel}',
                          style: _style(11, weight: FontWeight.w500),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                key: const ValueKey('delivery_rating_dismiss'),
                child: _Close(onTap: onDismiss, label: 'Dismiss reminder'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (submitted == null) ...[
            InkWell(
              onTap: onOpen,
              borderRadius: BorderRadius.circular(12),
              child: Row(
                children: [
                  _Avatar(order: order, scooter: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DELIVERY PARTNER • ${order.partnerRating} ★',
                          style: _style(
                            11,
                            color: _primary,
                            weight: FontWeight.w500,
                          ).copyWith(letterSpacing: 0.3),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          order.partnerName,
                          style: _style(
                            16,
                            weight: FontWeight.w600,
                            height: 22 / 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Delivered ${order.restaurant} order'
                          '${order.onTime ? ' on time' : ''}',
                          style: _style(12, color: _muted, height: 17 / 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, thickness: 1, color: _border),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Stars(
                        rating: rating,
                        onChange: onStar,
                        keyPrefix: 'delivery_rating_quick_star',
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap to rate & thank ${order.partnerShortName}',
                        style: _style(
                          11,
                          color: _muted,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('delivery_rating_rate_now'),
                  onPressed: onOpen,
                  style: FilledButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const StadiumBorder(),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Rate Now',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.arrow_forward, size: 14),
                    ],
                  ),
                ),
              ],
            ),
          ] else
            Row(
              children: [
                const Icon(Icons.verified, color: _success, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Thanks for rating ${order.partnerName}!',
                        style: _style(12, weight: FontWeight.w600),
                      ),
                      Text(
                        'Your ${submitted?.stars ?? 0}-star'
                        '${submitted?.restaurant ?? false ? ' restaurant' : ' delivery'}'
                        ' rating is saved.',
                        style: _style(12, color: _muted),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  key: const ValueKey('delivery_rating_edit'),
                  onPressed: onOpen,
                  child: Text(
                    'Edit',
                    style: _style(12, color: _primary, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

/// Bottom-up rating modal: delivery step -> restaurant step -> success.
class DeliveryRatingSheet extends StatefulWidget {
  const DeliveryRatingSheet({
    super.key,
    required this.order,
    required this.initialStars,
    required this.initialStep,
    required this.onSaved,
    this.onSubmit,
    this.previous,
  });

  final CompletedDelivery order;
  final int initialStars;
  final RatingStep initialStep;
  final DeliveryFeedback? previous;
  final SaveDeliveryRating? onSubmit;
  final ValueChanged<DeliveryFeedback> onSaved;

  @override
  State<DeliveryRatingSheet> createState() => _DeliveryRatingSheetState();
}

class _DeliveryRatingSheetState extends State<DeliveryRatingSheet> {
  static const partnerOptions = [
    'On time',
    'Polite & friendly',
    'Careful handling',
    'Followed instructions',
  ];
  static const restaurantOptions = [
    'Tasty & fresh',
    'Good portion',
    'Piping hot',
    'Great packaging',
  ];
  static const labels = [
    'Tap a star to rate',
    'Needs work — sorry about that',
    'Okay, could be better',
    'Good',
    'Great!',
    'Loved it!',
  ];

  late RatingStep _step;
  late int _stars;
  late Set<String> _compliments;
  late TextEditingController _note;
  bool _busy = false;
  DeliveryFeedback? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _step = widget.initialStep;
    _stars = widget.initialStars.clamp(1, 5).toInt();
    _compliments = {...?widget.previous?.compliments};
    _note = TextEditingController(text: widget.previous?.note ?? '');
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _isRestaurant => _step == RatingStep.restaurant;

  void _close() {
    if (!_busy) Navigator.of(context).pop();
  }

  void _goRestaurant() {
    setState(() {
      _step = RatingStep.restaurant;
      _stars = 4;
      _compliments = <String>{};
      _note.clear();
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_busy || _stars == 0) return;
    FocusScope.of(context).unfocus();
    final feedback = DeliveryFeedback(
      orderId: widget.order.orderId,
      stars: _stars,
      compliments: _compliments,
      note: _note.text.trim(),
      restaurant: _isRestaurant,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.onSubmit != null) await widget.onSubmit!(feedback);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not save rating. Please try again.';
        });
      }
      return;
    }
    if (!mounted) return;
    widget.onSaved(feedback);
    if (_isRestaurant) {
      setState(() {
        _result = feedback;
        _busy = false;
      });
    } else {
      _busy = false;
      _goRestaurant();
    }
  }

  Widget _choice(String text, bool active, VoidCallback onTap) => Semantics(
    selected: active,
    button: true,
    child: GestureDetector(
      onTap: _busy ? null : onTap,
      child: AnimatedContainer(
        duration: _speed,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? _pink : Colors.white,
          border: Border.all(color: active ? _primary : _border),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: _style(
            12,
            color: active ? _primary : _ink,
            weight: FontWeight.w600,
          ),
        ),
      ),
    ),
  );

  Widget _button(String label, VoidCallback? action, {Key? key}) => SizedBox(
    key: key,
    width: double.infinity,
    child: FilledButton(
      onPressed: action,
      style: FilledButton.styleFrom(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFFF7DDD6),
        disabledForegroundColor: _muted,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final media = MediaQuery.of(context);
    return PopScope(
      canPop: !_busy,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 460,
              maxHeight: media.size.height * 0.92,
            ),
            child: Material(
              key: ValueKey(
                _isRestaurant
                    ? 'restaurant_rating_sheet'
                    : 'delivery_rating_sheet',
              ),
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: const BorderSide(color: _border),
              ),
              clipBehavior: Clip.antiAlias,
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 32,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: _border,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            Positioned(
                              right: 0,
                              child: _Close(
                                onTap: _busy ? null : _close,
                                label: 'Close rating card',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        child: _result == null
                            ? _form(order)
                            : _confirmation(order, _result!),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _form(CompletedDelivery order) => Column(
    key: ValueKey(_isRestaurant ? 'restaurant_form' : 'delivery_form'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: _low,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: _success, size: 15),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                'Order delivered • ${order.restaurant}',
                style: _style(12, height: 17 / 12),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              order.orderId,
              style: _style(
                11,
                color: _muted,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Center(
        child: _isRestaurant
            ? Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: _pink,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.restaurant_rounded,
                  color: _primary,
                  size: 32,
                ),
              )
            : _Avatar(order: order),
      ),
      const SizedBox(height: 8),
      Text(
        _isRestaurant
            ? 'How was your meal from ${order.restaurant}?'
            : 'How was your delivery with ${order.partnerName}?',
        textAlign: TextAlign.center,
        style: _style(
          22,
          weight: FontWeight.w700,
          height: 28 / 22,
        ).copyWith(letterSpacing: -0.2),
      ),
      const SizedBox(height: 4),
      Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: _isRestaurant
            ? [
                const Icon(Icons.restaurant_menu, size: 13, color: _gold),
                Text(order.dish, style: _style(12, color: _muted)),
                const Text('•', style: TextStyle(color: _outline)),
                Text(order.deliveryTimeLabel, style: _style(12, color: _muted)),
              ]
            : [
                const Icon(Icons.star_rounded, size: 13, color: _gold),
                Text(
                  '${order.partnerRating} rating',
                  style: _style(12, color: _muted),
                ),
                const Text('•', style: TextStyle(color: _outline)),
                Text(
                  '${order.deliveryCountLabel} deliveries',
                  style: _style(12, color: _muted),
                ),
                const Text('•', style: TextStyle(color: _outline)),
                Text(order.deliveryTimeLabel, style: _style(12, color: _muted)),
              ],
      ),
      const SizedBox(height: 20),
      Center(
        child: _Stars(
          rating: _stars,
          large: true,
          onChange: _busy ? null : (n) => setState(() => _stars = n),
          keyPrefix: _isRestaurant
              ? 'restaurant_rating_star'
              : 'delivery_rating_star',
        ),
      ),
      const SizedBox(height: 4),
      Text(
        labels[_stars],
        textAlign: TextAlign.center,
        style: _style(
          12,
          color: _stars == 0 ? _muted : _primary,
          weight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 20),
      Text(
        _isRestaurant ? 'What did you enjoy?' : 'What went well?',
        style: _style(12, weight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: (_isRestaurant ? restaurantOptions : partnerOptions)
            .map(
              (s) => _choice(
                s,
                _compliments.contains(s),
                () => setState(() {
                  if (!_compliments.add(s)) _compliments.remove(s);
                }),
              ),
            )
            .toList(),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _note,
        enabled: !_busy,
        style: _style(13),
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: _isRestaurant
              ? 'Tell us about the food (optional)'
              : 'Say thanks or share feedback (optional)',
          hintStyle: _style(13, color: _muted),
          filled: true,
          fillColor: _low,
          isDense: true,
          contentPadding: const EdgeInsets.all(12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _primary),
          ),
        ),
      ),
      const SizedBox(height: 16),
      if (_error != null) ...[
        Text(_error!, style: _style(12, color: Colors.red.shade800)),
        const SizedBox(height: 8),
      ],
      _button(
        _busy
            ? 'Saving…'
            : _stars == 0
            ? 'Select a star rating'
            : _isRestaurant
            ? 'Submit restaurant rating'
            : 'Submit delivery rating',
        _busy || _stars == 0 ? null : _submit,
        key: ValueKey(
          _isRestaurant ? 'restaurant_rating_submit' : 'delivery_rating_submit',
        ),
      ),
      if (!_isRestaurant) ...[
        const SizedBox(height: 8),
        TextButton(
          key: const ValueKey('delivery_rating_skip'),
          onPressed: _busy ? null : _goRestaurant,
          child: Text(
            'Skip Delivery Rating',
            style: _style(12, color: _muted, weight: FontWeight.w600),
          ),
        ),
      ],
    ],
  );

  Widget _confirmation(CompletedDelivery order, DeliveryFeedback feedback) =>
      Column(
        key: const ValueKey('rating_success'),
        children: [
          const SizedBox(height: 16),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: _low,
              shape: BoxShape.circle,
              border: Border.all(color: _border),
            ),
            child: const Icon(Icons.verified, size: 28, color: _success),
          ),
          const SizedBox(height: 16),
          Text(
            'Thanks for your feedback!',
            textAlign: TextAlign.center,
            style: _style(22, weight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Your ${feedback.stars}-star rating has been submitted.',
            textAlign: TextAlign.center,
            style: _style(13, color: _muted, height: 19 / 13),
          ),
          const SizedBox(height: 16),
          _button('Done', _close, key: const ValueKey('rating_done')),
          const SizedBox(height: 16),
        ],
      );
}
