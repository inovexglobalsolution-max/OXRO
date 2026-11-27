import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/app/repositories/order_rating_repo.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/food_image.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/features/account/data/avatar_picker.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/order_rating_store.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/widgets/rating_controls.dart';
import 'package:oxro/features/orders/presentation/widgets/rating_palette.dart';

const _restaurantTags = <(String, IconData)>[
  ('Taste & Flavors 🍛', Icons.lunch_dining_outlined),
  ('Warm & Fresh 🔥', Icons.local_fire_department_outlined),
  ('Spill-proof Packaging 📦', Icons.inventory_2_outlined),
  ('Portion Size 👍', Icons.recommend_outlined),
  ('Authentic Aroma 🌿', Icons.spa_outlined),
];

const _reactions = <int, String>{
  1: 'Needs Improvement 😕',
  2: 'Could be Better 🤔',
  3: 'Good & Satisfying 🍽️',
  4: 'Great Meal & Flavors! 😋',
  5: 'Loved it! Truly Delicious! 😋🔥',
};

/// Stitch "Rate Restaurant Food" — Step 2 of 2.
class RateRestaurantScreen extends StatefulWidget {
  const RateRestaurantScreen({
    super.key,
    required this.orderId,
    this.restaurantId,
    this.restaurantName,
    this.cuisines,
    this.imageUrl,
    this.products = const [],
  });

  final String orderId;
  final String? restaurantId;
  final String? restaurantName;
  final String? cuisines;
  final String? imageUrl;
  final List<Product> products;

  @visibleForTesting
  static Future<List<Uint8List>> Function()? debugPickPhotos;

  @override
  State<RateRestaurantScreen> createState() => _RateRestaurantScreenState();
}

class _RateRestaurantScreenState extends State<RateRestaurantScreen> {
  int _stars = 5;
  final _tags = <String>{'Taste & Flavors 🍛', 'Warm & Fresh 🔥'};
  final _dishStars = <int, int>{};
  final _photos = <Uint8List>[];
  final _noteCtrl = TextEditingController();
  bool _noteError = false;
  bool _saving = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final picked = RateRestaurantScreen.debugPickPhotos != null
        ? await RateRestaurantScreen.debugPickPhotos!()
        : await AvatarPicker.instance.pickMany(max: 4);
    if (picked.isEmpty || !mounted) return;
    setState(() => _photos.addAll(picked.take(4 - _photos.length)));
  }

  Future<void> _submit() async {
    if (_saving) return;
    final existing = OrderRatingStore.instance.forOrder(widget.orderId);
    if (existing?.hasRestaurantRating ?? false) {
      showOxroSnack(context, 'You already rated this restaurant');
      return;
    }
    if (_stars == 0) {
      showOxroSnack(context, 'Please select a star rating');
      return;
    }
    if (_stars <= 3 && _noteCtrl.text.trim().isEmpty) {
      setState(() => _noteError = true);
      showOxroSnack(context, 'Please tell us what went wrong');
      return;
    }
    setState(() => _saving = true);

    final paths = <String>[];
    if (CustomerIdentity.networkEnabled) {
      for (var i = 0; i < _photos.length; i++) {
        try {
          final path = await OrderRatingRepo().uploadPhoto(
            orderId: widget.orderId,
            index: i,
            bytes: _photos[i],
          );
          if (path != null) paths.add(path);
        } catch (_) {
          // A failed photo upload must not block the rating itself.
        }
      }
    } else {
      for (var i = 0; i < _photos.length; i++) {
        paths.add('memory://photo_$i');
      }
    }

    final order = OrderStore.instance.byId(widget.orderId);
    await OrderRatingStore.instance.submitRestaurant(
      orderId: widget.orderId,
      stars: _stars,
      tags: _tags.toList(),
      note: _noteCtrl.text,
      restaurantId: widget.restaurantId ?? order?.restaurantId,
      restaurantName: widget.restaurantName ?? order?.kitchenName ?? '',
      partnerId: existing?.partnerId,
      partnerName: existing?.partnerName ?? '',
      dishStars: Map.unmodifiable(_dishStars),
      photoPaths: paths,
    );
    if (!mounted) return;
    showOxroSnack(context, 'Review shared!');
    Navigator.pop(context, true);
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

  Widget _pill(
    String label, {
    required Color bg,
    required Color fg,
    EdgeInsets? padding,
  }) => Container(
    padding: padding ?? const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: RatingPalette.labelSm.copyWith(color: fg),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final order = OrderStore.instance.byId(widget.orderId);
    final products = widget.products.isNotEmpty
        ? widget.products
        : order?.products ?? const <Product>[];
    final existing = OrderRatingStore.instance.forOrder(widget.orderId);
    final already = existing?.hasRestaurantRating ?? false;
    final name = widget.restaurantName ?? order?.kitchenName ?? 'Restaurant';
    final cuisines =
        widget.cuisines ??
        (products.isEmpty
            ? 'Authentic cuisine'
            : products.first.restaurantName ?? name);
    final reaction = _reactions[_stars] ?? 'Rate the food to begin';

    return Scaffold(
      key: const ValueKey('rate_restaurant_screen'),
      backgroundColor: RatingPalette.surface,
      appBar: AppBar(
        backgroundColor: RatingPalette.surface,
        elevation: 0,
        leading: IconButton(
          key: const ValueKey('rate_restaurant_close'),
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.close_rounded,
            size: 24,
            color: RatingPalette.onSurface,
          ),
        ),
        title: const Text(
          'Rate Restaurant Food',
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
          color: RatingPalette.surface.withValues(alpha: 0.9),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F1E293B),
              blurRadius: 32,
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
              height: 56,
              child: ElevatedButton(
                key: const ValueKey('rate_restaurant_submit'),
                onPressed: already || _saving ? null : _submit,
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  backgroundColor: RatingPalette.primaryContainer,
                  foregroundColor: RatingPalette.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.auto_awesome_rounded, size: 20),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          already
                              ? 'Review submitted'
                              : _saving
                              ? 'Submitting...'
                              : 'Submit Complete Review (Earn ₹25 Credits) ✨',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Skip & Finish', style: RatingPalette.label),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        key: const ValueKey('rate_restaurant_scroll'),
        padding: EdgeInsets.fromLTRB(context.padX, 16, context.padX, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _pill(
                  'STEP 2 OF 2',
                  bg: RatingPalette.primaryFixed,
                  fg: RatingPalette.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Food & Kitchen Review',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RatingPalette.label,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    behavior: HitTestBehavior.opaque,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.arrow_back_rounded,
                          size: 16,
                          color: RatingPalette.primary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Delivery Rated',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RatingPalette.labelSm.copyWith(
                              color: RatingPalette.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: const SizedBox(
                height: 6,
                child: ColoredBox(color: RatingPalette.primaryContainer),
              ),
            ),
            const SizedBox(height: 16),
            _card(
              context,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FoodImage(
                        imageUrl: widget.imageUrl,
                        colors: const [
                          RatingPalette.primary,
                          RatingPalette.primaryContainer,
                        ],
                        icon: Icons.restaurant_rounded,
                        width: 56,
                        height: 56,
                        radius: 12,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.stars_rounded,
                                  size: 16,
                                  color: RatingPalette.tertiary,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'CULINARY EXCELLENCE',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: RatingPalette.labelSm.copyWith(
                                      color: RatingPalette.tertiary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              name,
                              key: const ValueKey('rate_restaurant_name'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: RatingPalette.headline,
                            ),
                            Text(
                              '${order?.date ?? 'Today'} • $cuisines',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                        key: const ValueKey('rate_restaurant_rated'),
                        'You rated ${existing!.restaurantStars} stars — thanks!',
                        style: RatingPalette.label.copyWith(
                          color: RatingPalette.secondary,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: RatingPalette.surfaceLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 32,
                          height: 32,
                          child: Stack(
                            children: [
                              for (var i = 0; i < products.take(3).length; i++)
                                Positioned(
                                  left: i * 10.0,
                                  child: CircleAvatar(
                                    radius: 16,
                                    backgroundColor: products[i].colors.last,
                                    child: Icon(
                                      products[i].icon,
                                      size: 14,
                                      color: RatingPalette.onSurface,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${products.length} Items: ${products.take(3).map((p) => p.name).join(', ')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RatingPalette.label,
                          ),
                        ),
                        _pill(
                          'Delivered Hot',
                          bg: RatingPalette.secondaryContainer.withValues(
                            alpha: 0.3,
                          ),
                          fg: RatingPalette.secondary,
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'HOW WAS THE TASTE & PREPARATION?',
                    textAlign: TextAlign.center,
                    style: RatingPalette.labelSm.copyWith(
                      color: RatingPalette.onSurfaceVariant,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Rate Your Culinary Feast',
                    textAlign: TextAlign.center,
                    style: RatingPalette.headlineMd,
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: RatingPalette.primaryFixed.withValues(
                          alpha: 0.6,
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.restaurant_menu_rounded,
                            size: 18,
                            color: RatingPalette.primary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              reaction,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: RatingPalette.label.copyWith(
                                color: RatingPalette.onPrimaryFixed,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: StarRow(
                      keyPrefix: 'rate_restaurant_star',
                      value: _stars,
                      size: 40,
                      color: const Color(0xFFF59E0B),
                      onChanged: (v) => setState(() {
                        _stars = v;
                        if (v > 3) _noteError = false;
                      }),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (label, icon) in _restaurantTags)
                        GestureDetector(
                          key: ValueKey(
                            'rate_restaurant_tag_${TagChips.slug(label)}',
                          ),
                          onTap: () => setState(() {
                            if (!_tags.add(label)) _tags.remove(label);
                          }),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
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
                                  icon,
                                  size: 16,
                                  color: _tags.contains(label)
                                      ? RatingPalette.primary
                                      : RatingPalette.secondary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: RatingPalette.label.copyWith(
                                      color: _tags.contains(label)
                                          ? RatingPalette.onPrimaryFixed
                                          : RatingPalette.onSurface,
                                    ),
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Rate individual dishes',
                              style: RatingPalette.headline,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Help the master chef tailor your next order',
                              style: RatingPalette.bodySm,
                            ),
                          ],
                        ),
                      ),
                      _pill(
                        '${products.length} items',
                        bg: Colors.transparent,
                        fg: RatingPalette.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final p in products)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: RatingPalette.surfaceLow,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            FoodImage(
                              imageUrl: p.imageUrl,
                              colors: p.colors,
                              icon: p.icon,
                              width: 48,
                              height: 48,
                              radius: 12,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: RatingPalette.label.copyWith(
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    p.restaurantName ?? p.brand,
                                    style: RatingPalette.bodySm,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              key: ValueKey('rate_dish_like_${p.id}'),
                              tooltip: 'Liked',
                              onPressed: () =>
                                  setState(() => _dishStars[p.id] = 5),
                              icon: Icon(
                                Icons.thumb_up_rounded,
                                size: 20,
                                color: _dishStars[p.id] == 5
                                    ? RatingPalette.secondary
                                    : RatingPalette.onSurfaceVariant,
                              ),
                            ),
                            IconButton(
                              key: ValueKey('rate_dish_dislike_${p.id}'),
                              tooltip: 'Did not like',
                              onPressed: () =>
                                  setState(() => _dishStars[p.id] = 1),
                              icon: Icon(
                                Icons.thumb_down_rounded,
                                size: 20,
                                color: _dishStars[p.id] == 1
                                    ? RatingPalette.onErrorContainer
                                    : RatingPalette.onSurfaceVariant,
                              ),
                            ),
                          ],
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.add_a_photo_outlined,
                        size: 22,
                        color: RatingPalette.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Add Dish Photos',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RatingPalette.headline,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: _pill(
                          '+₹25 Foodie Credits 📸',
                          bg: RatingPalette.secondaryContainer,
                          fg: RatingPalette.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Photos help fellow diners discover authentic textures and portion scales.',
                    style: RatingPalette.bodySm,
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    key: const ValueKey('rate_dish_upload'),
                    onTap: _pickPhotos,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 128,
                      decoration: BoxDecoration(
                        color: RatingPalette.surfaceLow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(
                              color: RatingPalette.primaryFixed,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.cloud_upload_outlined,
                              size: 26,
                              color: RatingPalette.onPrimaryFixed,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Tap to snap or upload meal photos',
                            style: RatingPalette.label,
                          ),
                          const Text(
                            'PNG, JPG up to 10MB • Max 4 photos',
                            style: RatingPalette.bodySm,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_photos.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          for (var i = 0; i < _photos.length; i++)
                            Stack(
                              key: ValueKey('rate_photo_$i'),
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.memory(
                                    _photos[i],
                                    width: 72,
                                    height: 72,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  child: GestureDetector(
                                    key: ValueKey('rate_photo_remove_$i'),
                                    onTap: () =>
                                        setState(() => _photos.removeAt(i)),
                                    child: const CircleAvatar(
                                      radius: 10,
                                      backgroundColor: RatingPalette.onSurface,
                                      child: Icon(
                                        Icons.check,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Detailed Dining Notes',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RatingPalette.headline,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: RatingPalette.tertiaryFixed,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.military_tech_rounded,
                              size: 14,
                              color: RatingPalette.onTertiaryFixed,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Epicure Badge',
                              style: RatingPalette.labelSm.copyWith(
                                color: RatingPalette.onTertiaryFixed,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('rate_restaurant_note'),
                    controller: _noteCtrl,
                    maxLines: 3,
                    maxLength: 300,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText:
                          'Tell fellow foodies what made this meal special...',
                      filled: true,
                      fillColor: RatingPalette.surfaceLow,
                      border: const OutlineInputBorder(
                        borderSide: BorderSide.none,
                      ),
                      errorText: _noteError
                          ? 'A valid reason must be entered'
                          : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        size: 15,
                        color: RatingPalette.tertiary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Constructive reviews earn Epicure badge 🏅',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RatingPalette.bodySm,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${_noteCtrl.text.length}/300',
                        style: RatingPalette.labelSm.copyWith(
                          color: RatingPalette.onSurfaceVariant,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
