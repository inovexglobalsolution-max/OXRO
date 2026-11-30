import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:oxro/app/widgets/food_image.dart';
import 'package:oxro/features/account/data/profile_store.dart';
import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/presentation/widgets/order_rating_style.dart';

enum OrderRatingFlow { quick, details, delivery }

enum OrderRatingStep { delivery, restaurant }

class OrderRatingFeedback {
  const OrderRatingFeedback({
    required this.orderId,
    required this.stars,
    required this.restaurant,
    required this.tags,
  });

  final String orderId;
  final int stars;
  final bool restaurant;
  final List<String> tags;
}

class OrderDeliveredRatingScreen extends StatefulWidget {
  const OrderDeliveredRatingScreen({
    super.key,
    required this.orderId,
    required this.restaurantName,
    this.restaurantId,
    this.locality = '',
    this.dish = '',
    this.partnerName = 'Delivery partner',
    this.partnerShortName = 'Partner',
    this.partnerScore = '5',
    this.deliveryCountLabel = '2k+ orders delivered',
    this.addressSnapshot,
    this.place = 'Home',
    this.time = '',
    this.imageUrl,
    this.initialPartnerStars = 0,
    this.initialFoodStars = 0,
    this.flow = OrderRatingFlow.details,
    this.initialStep = OrderRatingStep.delivery,
    this.onSubmit,
    this.onSaved,
  });

  final String orderId;
  final String restaurantName;
  final String? restaurantId;
  final String locality;
  final String dish;
  final String partnerName;
  final String partnerShortName;
  final String partnerScore;
  final String deliveryCountLabel;
  final Map<String, dynamic>? addressSnapshot;
  final String place;
  final String time;
  final String? imageUrl;
  final int initialPartnerStars;
  final int initialFoodStars;
  final OrderRatingFlow flow;
  final OrderRatingStep initialStep;
  final Future<void> Function(int stars, bool restaurant)? onSubmit;
  final ValueChanged<OrderRatingFeedback>? onSaved;

  @override
  State<OrderDeliveredRatingScreen> createState() =>
      _OrderDeliveredRatingScreenState();
}

class _OrderDeliveredRatingScreenState extends State<OrderDeliveredRatingScreen>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  late final AnimationController _float;
  late int _partner;
  late int _food;
  late OrderRatingStep _step;
  final _compliments = <String>{};
  String? _pack;
  bool _busy = false;
  bool _done = false;
  double _offset = 0;

  bool get _deliveryFlow => widget.flow == OrderRatingFlow.delivery;
  bool get _restaurantStep => _step == OrderRatingStep.restaurant;
  bool get _partnerActive => !_deliveryFlow || !_restaurantStep;
  bool get _foodActive => !_deliveryFlow || _restaurantStep;
  bool get _locked => _busy || _done;
  bool get _canSubmit =>
      !_locked &&
      (_deliveryFlow
          ? (_restaurantStep ? _food > 0 : _partner > 0)
          : _partner > 0 || _food > 0);

  String get _rootKey => switch (widget.flow) {
    OrderRatingFlow.quick => 'quick_review_sheet',
    OrderRatingFlow.details => 'order_rating_screen',
    OrderRatingFlow.delivery =>
      _restaurantStep ? 'restaurant_rating_sheet' : 'delivery_rating_sheet',
  };

  String get _partnerPrefix => switch (widget.flow) {
    OrderRatingFlow.quick => 'quick_review_rider_star',
    OrderRatingFlow.details => 'order_rate_partner_star',
    OrderRatingFlow.delivery => 'delivery_rating_star',
  };
  String get _foodPrefix => switch (widget.flow) {
    OrderRatingFlow.quick => 'quick_review_food_star',
    OrderRatingFlow.details => 'order_rate_food_star',
    OrderRatingFlow.delivery => 'restaurant_rating_star',
  };
  String get _submitKey => switch (widget.flow) {
    OrderRatingFlow.quick => 'quick_review_submit',
    OrderRatingFlow.details => 'order_rating_submit',
    OrderRatingFlow.delivery =>
      _restaurantStep ? 'restaurant_rating_submit' : 'delivery_rating_submit',
  };

  @override
  void initState() {
    super.initState();
    _step = widget.initialStep;
    if (_deliveryFlow) {
      _partner = widget.initialPartnerStars.clamp(1, 5).toInt();
      _food = _restaurantStep ? widget.initialFoodStars.clamp(1, 5).toInt() : 0;
    } else {
      _partner = widget.initialPartnerStars > 0
          ? widget.initialPartnerStars.clamp(1, 5).toInt()
          : 5;
      _food = widget.initialFoodStars.clamp(0, 5).toInt();
    }
    _float = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _scroll.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _float.stop();
      _float.value = 0;
    } else if (!_float.isCompleted) {
      _float.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _float.dispose();
    super.dispose();
  }

  void _onScroll() =>
      setState(() => _offset = (_scroll.offset / 320).clamp(0.0, 1.0));

  Map<String, dynamic>? get _address =>
      widget.addressSnapshot ??
      AddressStore.instance.address?.toOrderSnapshot();

  String get _customerLabel {
    final name =
        _address?['name']?.toString().trim() ??
        ProfileStore.instance.name?.trim() ??
        'Customer';
    final phone =
        _address?['phone']?.toString().trim() ??
        ProfileStore.instance.phone?.trim() ??
        '';
    return phone.isEmpty ? name : '$name • $phone';
  }

  String get _addressText {
    final a = _address;
    if (a == null) return 'Address not saved';
    final parts = [
      a['line']?.toString().trim(),
      a['city']?.toString().trim(),
      a['pin']?.toString().trim(),
    ].where((part) => part != null && part.isNotEmpty).cast<String>();
    return parts.join(', ');
  }

  String get _deliveredPlace {
    final label = _address?['label']?.toString().trim();
    if (widget.place.isNotEmpty && widget.place != 'Home') return widget.place;
    return label?.isNotEmpty == true ? label! : 'Home';
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: OrderRatingStyle.navy,
        ),
      );
  }

  void _action(VoidCallback? callback, String label) {
    if (callback != null) {
      callback();
    } else {
      _notice('$label — not connected');
    }
  }

  List<String> get _tags => [
    ..._compliments,
    if (_pack != null) 'Packaging: ${_pack == 'good' ? 'Good' : 'Not good'}',
  ];

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() => _busy = true);
    try {
      if (_deliveryFlow) {
        final restaurant = _restaurantStep;
        final stars = restaurant ? _food : _partner;
        if (widget.onSubmit != null) {
          await widget.onSubmit!(stars, restaurant);
        }
        final feedback = OrderRatingFeedback(
          orderId: widget.orderId,
          stars: stars,
          restaurant: restaurant,
          tags: _tags,
        );
        widget.onSaved?.call(feedback);
        if (!mounted) return;
        if (restaurant) {
          setState(() => _done = true);
        } else {
          setState(() {
            _step = OrderRatingStep.restaurant;
            _food = 4;
            _compliments.clear();
            _pack = null;
          });
        }
      } else {
        if (_partner > 0) {
          await OrderRatingStore.instance.submitPartner(
            orderId: widget.orderId,
            stars: _partner,
            tags: _tags,
            note: '',
            partnerName: widget.partnerName,
            restaurantId: widget.restaurantId,
            restaurantName: widget.restaurantName,
          );
        }
        if (_food > 0) {
          await OrderRatingStore.instance.submitRestaurant(
            orderId: widget.orderId,
            stars: _food,
            tags: _tags,
            note: '',
            restaurantId: widget.restaurantId,
            restaurantName: widget.restaurantName,
            partnerName: widget.partnerName,
            dishStars: const {},
            photoPaths: const [],
          );
        }
        if (mounted) Navigator.of(context).pop();
      }
    } catch (_) {
      _notice('Unable to submit rating. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _skipDelivery() {
    if (_locked) return;
    setState(() {
      _step = OrderRatingStep.restaurant;
      _food = 0;
      _compliments.clear();
      _pack = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: ValueKey(_rootKey),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: Stack(
              children: [
                Positioned.fill(child: _body()),
                Positioned(left: 0, right: 0, bottom: 0, child: _bar()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _text(
    String value,
    double size, {
    Color color = OrderRatingStyle.ink,
    FontWeight weight = FontWeight.w400,
    int? maxLines,
  }) {
    return Text(
      value,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: OrderRatingStyle.text(size, color: color, weight: weight),
    );
  }

  Widget _circle(
    IconData icon,
    VoidCallback onTap,
    String tooltip, {
    Key? buttonKey,
    Color bg = OrderRatingStyle.ice,
    Color fg = OrderRatingStyle.navy,
  }) {
    return SizedBox(
      width: 36,
      height: 36,
      child: IconButton(
        key: buttonKey,
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(backgroundColor: bg, foregroundColor: fg),
        onPressed: onTap,
        icon: Icon(icon, size: 19),
      ),
    );
  }

  Widget _pill(
    String label, {
    IconData? icon,
    Color bg = OrderRatingStyle.ice,
    Color fg = OrderRatingStyle.navy,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: _text(
              label,
              11,
              color: fg,
              weight: FontWeight.w500,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(Widget child) => Container(
    padding: const EdgeInsets.all(16),
    decoration: OrderRatingStyle.card,
    child: child,
  );

  Widget _photo(String path, double size, {bool round = false}) => Container(
    width: size,
    height: size,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: OrderRatingStyle.ice,
      borderRadius: BorderRadius.circular(round ? size / 2 : 16),
      border: Border.all(color: OrderRatingStyle.ice, width: round ? 2 : 1),
    ),
    child: Image.asset(
      path,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Icon(
        round ? Icons.person : Icons.restaurant,
        color: OrderRatingStyle.navy,
      ),
    ),
  );

  Widget _heading() => Container(
    margin: const EdgeInsets.fromLTRB(8, 12, 8, 0),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0x80ADC6FF)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14002E69),
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: Row(
      children: [
        _circle(
          Icons.keyboard_arrow_down,
          () => Navigator.of(context).maybePop(),
          'Close',
          buttonKey: const ValueKey('rating_back'),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _text(
                widget.restaurantName,
                18,
                color: OrderRatingStyle.navy,
                weight: FontWeight.w600,
                maxLines: 1,
              ),
              _text(
                'Order #${widget.orderId}',
                11,
                color: OrderRatingStyle.muted,
              ),
            ],
          ),
        ),
        _pill(
          'Delivered',
          icon: Icons.check_circle,
          bg: OrderRatingStyle.green,
          fg: Colors.white,
        ),
      ],
    ),
  );

  Widget _hero() => Opacity(
    opacity: 1 - _offset * 0.65,
    child: Transform.translate(
      offset: Offset(0, -_offset * 24),
      child: Container(
        constraints: const BoxConstraints(minHeight: 340),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0x4D15803D)),
                borderRadius: BorderRadius.circular(99),
              ),
              child: _pill(
                'On-time Delivery',
                icon: Icons.verified,
                bg: Colors.white,
                fg: OrderRatingStyle.green,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 256,
              height: 208,
              child: AnimatedBuilder(
                animation: _float,
                builder: (context, child) {
                  final wave = (1 - math.cos(_float.value * 2 * math.pi)) / 2;
                  return Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      Transform.translate(
                        offset: Offset(0, -7 * wave),
                        child: Transform.rotate(
                          angle: -0.02618 * wave,
                          child: Transform.scale(
                            scale: 1 + 0.03 * wave,
                            child: child,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 24,
                        top: 8 - 6 * wave,
                        child: Transform.scale(
                          scale: 0.85 + 0.3 * wave,
                          child: const Icon(
                            Icons.auto_awesome,
                            color: OrderRatingStyle.gold,
                            size: 23,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 24,
                        top: 24 - 6 * wave,
                        child: Transform.scale(
                          scale: 0.9 + 0.25 * wave,
                          child: const Icon(
                            Icons.check_circle,
                            color: OrderRatingStyle.green,
                            size: 23,
                          ),
                        ),
                      ),
                    ],
                  );
                },
                child: Image.asset(
                  'assets/orders/brown_parcel_delivered.png',
                  width: 176,
                  height: 176,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.shopping_bag,
                    size: 150,
                    color: Color(0xFFC89757),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _text(
              'Order delivered at $_deliveredPlace',
              24,
              color: OrderRatingStyle.navy,
              weight: FontWeight.w700,
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.time.isNotEmpty)
                  _pill(widget.time, icon: Icons.schedule),
                if (widget.dish.isNotEmpty)
                  _pill(
                    widget.dish,
                    icon: Icons.restaurant_menu,
                    bg: const Color(0x26F59E0B),
                    fg: const Color(0xFF904D00),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Widget _star(int number, int current, String prefix, bool active) {
    final selected = number <= current;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Rate $number stars',
      child: InkResponse(
        key: ValueKey('${prefix}_$number'),
        onTap: _locked || !active
            ? null
            : () => setState(() {
                if (prefix == _foodPrefix) {
                  _food = number;
                } else {
                  _partner = number;
                }
              }),
        radius: 22,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(selected),
            tween: Tween(
              begin: selected && !MediaQuery.disableAnimationsOf(context)
                  ? 0.75
                  : 1.0,
              end: 1.0,
            ),
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutBack,
            builder: (_, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Icon(
              selected ? Icons.star : Icons.star_border,
              color: selected
                  ? OrderRatingStyle.gold
                  : OrderRatingStyle.outline,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }

  Widget _ratingBlock(
    String label,
    IconData icon,
    int value,
    String prefix,
    bool active, {
    Map<int, String> labels = OrderRatingStyle.labels,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x73ECF0FF),
        border: Border.all(color: OrderRatingStyle.ice),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: OrderRatingStyle.navy, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: _text(label, 15, weight: FontWeight.w600, maxLines: 1),
              ),
              if (value > 0 && labels.containsKey(value))
                _text(labels[value]!, 11, color: OrderRatingStyle.navy),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 1; i <= 5; i++) _star(i, value, prefix, active),
            ],
          ),
        ],
      ),
    );
  }

  Widget _choice(
    String label,
    bool active,
    VoidCallback tap, {
    String? key,
    bool enabled = true,
  }) {
    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: active ? OrderRatingStyle.navy : Colors.white,
          border: Border.all(
            color: active ? OrderRatingStyle.navy : OrderRatingStyle.ice,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: key == null ? null : ValueKey(key),
            borderRadius: BorderRadius.circular(12),
            onTap: _locked || !enabled ? null : tap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
              child: _text(
                label,
                12,
                color: active ? Colors.white : OrderRatingStyle.navy,
                weight: FontWeight.w600,
                maxLines: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _link(IconData icon, String label, VoidCallback? callback) {
    return InkWell(
      onTap: () => _action(callback, label),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Icon(icon, color: OrderRatingStyle.navy, size: 17),
            const SizedBox(width: 8),
            Expanded(child: _text(label, 12)),
            const Icon(
              Icons.chevron_right,
              color: OrderRatingStyle.muted,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _partnerCard() => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _photo('assets/orders/rider_placeholder.png', 48, round: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _text(
                    widget.partnerName,
                    16,
                    weight: FontWeight.w600,
                    maxLines: 1,
                  ),
                  _text(
                    widget.deliveryCountLabel,
                    12,
                    color: OrderRatingStyle.muted,
                  ),
                ],
              ),
            ),
            _pill(
              widget.partnerScore,
              icon: Icons.star,
              bg: OrderRatingStyle.green,
              fg: Colors.white,
            ),
            const SizedBox(width: 8),
            _circle(Icons.call, () {}, 'Call partner'),
          ],
        ),
        const SizedBox(height: 12),
        _ratingBlock(
          'Rate ${widget.partnerShortName}',
          Icons.thumb_up_alt_outlined,
          _partner,
          _partnerPrefix,
          _partnerActive,
          labels: OrderRatingStyle.partnerLabels,
        ),
        const SizedBox(height: 12),
        _text(
          'Thank ${widget.partnerShortName} for a great delivery.',
          12,
          color: OrderRatingStyle.muted,
        ),
        const SizedBox(height: 12),
        const Divider(height: 1, color: OrderRatingStyle.ice),
        _link(
          Icons.verified_user_outlined,
          'Learn about delivery partner safety',
          null,
        ),
      ],
    ),
  );

  Widget _foodCard() => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (widget.imageUrl == null)
              _photo('assets/orders/food_dosa.jpg', 44)
            else
              FoodImage(
                imageUrl: widget.imageUrl,
                colors: const [OrderRatingStyle.navy, OrderRatingStyle.ice],
                icon: Icons.restaurant_rounded,
                width: 44,
                height: 44,
                radius: 16,
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _text(
                    widget.restaurantName,
                    16,
                    weight: FontWeight.w600,
                    maxLines: 1,
                  ),
                  if (widget.locality.isNotEmpty)
                    _text(
                      widget.locality,
                      12,
                      color: OrderRatingStyle.muted,
                      maxLines: 1,
                    ),
                ],
              ),
            ),
            _circle(Icons.call, () {}, 'Call restaurant'),
          ],
        ),
        const SizedBox(height: 12),
        _ratingBlock(
          'Rate food',
          Icons.restaurant,
          _food,
          _foodPrefix,
          _foodActive,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(
              Icons.shopping_bag_outlined,
              color: OrderRatingStyle.navy,
              size: 17,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _text(
                "How was the restaurant's packaging?",
                12,
                maxLines: 2,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _choice(
              'Good',
              _pack == 'good',
              () => setState(() => _pack = _pack == 'good' ? null : 'good'),
              key: 'rating_pack_good',
              enabled: _foodActive,
            ),
            const SizedBox(width: 8),
            _choice(
              'Not good',
              _pack == 'bad',
              () => setState(() => _pack = _pack == 'bad' ? null : 'bad'),
              key: 'rating_pack_bad',
              enabled: _foodActive,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tag in OrderRatingStyle.compliments)
              GestureDetector(
                key: ValueKey(
                  '${widget.flow == OrderRatingFlow.quick ? 'quick_review_compliment' : 'rating_compliment'}_${OrderRatingStyle.slug(tag)}',
                ),
                onTap: _locked || !_foodActive
                    ? null
                    : () => setState(() {
                        if (_compliments.contains(tag)) {
                          _compliments.remove(tag);
                        } else {
                          _compliments.add(tag);
                        }
                      }),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _compliments.contains(tag)
                        ? OrderRatingStyle.navy
                        : Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: OrderRatingStyle.ice),
                  ),
                  child: _text(
                    tag,
                    11,
                    color: _compliments.contains(tag)
                        ? Colors.white
                        : OrderRatingStyle.navy,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(height: 1, color: OrderRatingStyle.ice),
        _link(Icons.storefront, 'Hear from restaurants', null),
      ],
    ),
  );

  Widget _addressCard() => _card(
    Column(
      children: [
        Row(
          children: [
            const Icon(Icons.call, color: OrderRatingStyle.navy, size: 18),
            const SizedBox(width: 12),
            Expanded(child: _text(_customerLabel, 13)),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(height: 1, color: OrderRatingStyle.ice),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.home_outlined,
              color: OrderRatingStyle.navy,
              size: 18,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _text(
                    'Delivered at $_deliveredPlace',
                    15,
                    weight: FontWeight.w600,
                  ),
                  const SizedBox(height: 4),
                  _text(
                    _addressText,
                    12,
                    color: OrderRatingStyle.muted,
                    maxLines: 3,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(height: 1, color: OrderRatingStyle.ice),
        const SizedBox(height: 12),
        InkWell(
          onTap: () => _action(null, 'Support'),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: OrderRatingStyle.navy,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.support_agent,
                  color: Colors.white,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _text(
                      'Need help with your order?',
                      15,
                      weight: FontWeight.w600,
                    ),
                    _text(
                      'Get help & support',
                      12,
                      color: OrderRatingStyle.muted,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: OrderRatingStyle.muted,
                size: 20,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _sheet() => Container(
    padding: const EdgeInsets.fromLTRB(8, 12, 8, 24),
    decoration: OrderRatingStyle.sheet,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: OrderRatingStyle.blueLine,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (widget.flow == OrderRatingFlow.quick && widget.initialFoodStars > 0)
          Padding(
            key: const ValueKey('quick_review_transfer_pill'),
            padding: const EdgeInsets.only(bottom: 12),
            child: _pill(
              'Rating transferred from card: ★ ${widget.initialFoodStars}',
              icon: Icons.star,
            ),
          ),
        if (_deliveryFlow && !_restaurantStep)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const ValueKey('delivery_rating_skip'),
              onPressed: _skipDelivery,
              child: _text(
                'Skip for now',
                12,
                color: OrderRatingStyle.navy,
                weight: FontWeight.w600,
              ),
            ),
          ),
        _partnerCard(),
        const SizedBox(height: 16),
        _foodCard(),
        const SizedBox(height: 16),
        _addressCard(),
      ],
    ),
  );

  Widget _body() => SingleChildScrollView(
    controller: _scroll,
    child: Column(
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                OrderRatingStyle.ice,
                OrderRatingStyle.pale,
                Colors.white,
              ],
            ),
          ),
          child: Column(children: [_heading(), _hero()]),
        ),
        Transform.translate(offset: const Offset(0, -48), child: _sheet()),
        const SizedBox(height: 92),
      ],
    ),
  );

  Widget _bar() => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: OrderRatingStyle.ice)),
    ),
    child: _done
        ? Row(
            children: [
              Icon(
                Icons.check_circle,
                color: OrderRatingStyle.green,
                size: 20,
                key: const ValueKey('rating_success'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _text(
                  'Thanks for rating!',
                  14,
                  color: OrderRatingStyle.green,
                  weight: FontWeight.w600,
                ),
              ),
              FilledButton(
                key: const ValueKey('rating_done'),
                style: FilledButton.styleFrom(
                  backgroundColor: OrderRatingStyle.green,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Done'),
              ),
            ],
          )
        : Material(
            color: Colors.transparent,
            child: InkWell(
              key: ValueKey(_submitKey),
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                if (_canSubmit) _submit();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: _canSubmit
                      ? OrderRatingStyle.navy
                      : OrderRatingStyle.ice,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_busy)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: OrderRatingStyle.navy,
                        ),
                      ),
                    if (_busy) const SizedBox(width: 8),
                    Flexible(
                      child: _text(
                        _busy
                            ? 'Submitting…'
                            : !_canSubmit
                            ? 'Tap stars to rate & submit'
                            : 'Submit Rating',
                        14,
                        color: _canSubmit
                            ? Colors.white
                            : OrderRatingStyle.muted,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
  );
}
