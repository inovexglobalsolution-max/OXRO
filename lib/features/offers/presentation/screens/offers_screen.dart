import 'package:flutter/material.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/features/offers/data/offer_store.dart';
import 'package:oxro/features/offers/data/restaurant_offer.dart';
import 'package:oxro/features/home/data/food_filter.dart';
import 'package:oxro/features/home/data/food_preference_store.dart';
import 'package:oxro/features/restaurants/data/restaurant.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';
import 'package:oxro/features/restaurants/presentation/screens/restaurant_screen.dart';

/// Live offers published by registered OXRO restaurant partners.
class OffersScreen extends StatefulWidget {
  const OffersScreen({super.key, this.store});

  final OfferStore? store;

  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  OfferStore get _store => widget.store ?? OfferStore.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  Future<void> _boot() async {
    await _store.refresh();
    if (!mounted) return;
    await _store.markAllSeen();
  }

  void _openOffer(RestaurantOffer offer) {
    final restaurant = _restaurantFor(offer);
    if (restaurant != null) {
      pushScreen(context, RestaurantScreen(restaurantId: restaurant.id));
      return;
    }
    if (offer.restaurantId.isNotEmpty) {
      pushScreen(context, RestaurantScreen(restaurantId: offer.restaurantId));
      return;
    }
    showOxroSnack(
      context,
      'Open ${offer.restaurantName} from Home to order this offer.',
    );
  }

  Restaurant? _restaurantFor(RestaurantOffer offer) {
    if (offer.restaurantId.isNotEmpty) {
      final byId = RestaurantRepo.byId(offer.restaurantId);
      if (byId != null) return byId;
    }
    final name = offer.restaurantName.trim().toLowerCase();
    if (name.isEmpty) return null;
    for (final r in RestaurantRepo.all) {
      if (r.name.trim().toLowerCase() == name) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('offers_screen'),
      backgroundColor: OxroColors.pageBg,
      body: Column(
        children: [
          _header(context),
          Expanded(
            child: ListenableBuilder(
              listenable: _store,
              builder: (context, _) {
                if (_store.loading && !_store.loaded) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: OxroColors.royalBlue,
                    ),
                  );
                }
                final pref = FoodPreferenceStore.instance.activeFilter;
                final offers = pref == null
                    ? _store.offers
                    : _store.offers.where((o) {
                        final r = _restaurantFor(o);
                        return r == null ||
                            restaurantMatchesPreference(r, pref);
                      }).toList();
                if (offers.isEmpty) {
                  return _emptyState(context);
                }
                return RefreshIndicator(
                  color: OxroColors.royalBlue,
                  onRefresh: () async {
                    await _store.refresh();
                    await _store.markAllSeen();
                  },
                  child: ListView.separated(
                    key: const ValueKey('offers_list'),
                    padding: EdgeInsets.fromLTRB(
                      context.padX,
                      16,
                      context.padX,
                      24,
                    ),
                    itemCount: offers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final offer = offers[i];
                      return _OfferCard(
                        offer: offer,
                        restaurant: _restaurantFor(offer),
                        onOrder: () => _openOffer(offer),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: OxroColors.royalBlue,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(context.padX, 10, context.padX, 18),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.of(context).maybePop(),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OFFERS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Live deals from OXRO restaurant partners',
                      style: TextStyle(
                        color: Color(0xFFCFE0FF),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              ListenableBuilder(
                listenable: _store,
                builder: (context, _) {
                  final n = _store.unreadCount;
                  return Container(
                    key: const ValueKey('offers_unread_pill'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(
                      n > 0 ? '$n NEW' : 'LIVE',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.3,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 4),
              IconButton(
                key: const ValueKey('offers_refresh'),
                onPressed: () async {
                  await _store.refresh();
                  await _store.markAllSeen();
                },
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                tooltip: 'Refresh offers',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    final hasError = _store.error != null;
    return ListView(
      padding: EdgeInsets.symmetric(horizontal: context.padX, vertical: 60),
      children: [
        Icon(
          hasError ? Icons.cloud_off_rounded : Icons.local_offer_outlined,
          size: 54,
          color: OxroColors.royalBlue.withValues(alpha: 0.45),
        ),
        const SizedBox(height: 16),
        Text(
          hasError ? 'Could not load offers' : 'No live offers right now',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: OxroColors.charcoal,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          hasError
              ? (_store.error ?? 'Please try again.')
              : 'Restaurant partners publish new deals here. Check back soon.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: OxroColors.muted,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: TextButton.icon(
            key: const ValueKey('offers_empty_retry'),
            onPressed: () async {
              await _store.refresh();
              await _store.markAllSeen();
            },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text(
              'Refresh',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            style: TextButton.styleFrom(foregroundColor: OxroColors.royalBlue),
          ),
        ),
      ],
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.restaurant,
    required this.onOrder,
  });

  final RestaurantOffer offer;
  final Restaurant? restaurant;
  final VoidCallback onOrder;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('offer_card_${offer.id}'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: OxroColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12082B66),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _OfferImage(offer: offer, restaurant: restaurant),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              offer.restaurantName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OxroColors.royalBlue,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                          if (offer.unread)
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: OxroColors.skyBlue,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        offer.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OxroColors.charcoal,
                          fontSize: 15,
                          height: 1.2,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        offer.shortDescription,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OxroColors.muted,
                          fontSize: 11.5,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (offer.hasDiscount) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF2FF),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFC9DCFA)),
                    ),
                    child: Text(
                      offer.discountLabel,
                      style: const TextStyle(
                        color: OxroColors.royalBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.event_available_rounded,
                  size: 14,
                  color: OxroColors.muted,
                ),
                const SizedBox(width: 5),
                Text(
                  offer.validityLabel,
                  style: const TextStyle(
                    color: OxroColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  key: ValueKey('offer_cta_${offer.id}'),
                  onTap: onOrder,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: OxroColors.royalBlue,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33082B66),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Order Now',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (offer.terms.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              _TermsBlock(offer: offer),
            ],
          ],
        ),
      ),
    );
  }
}

class _OfferImage extends StatelessWidget {
  const _OfferImage({required this.offer, required this.restaurant});

  final RestaurantOffer offer;
  final Restaurant? restaurant;

  String get _url {
    if (offer.imageUrl.trim().isNotEmpty) return offer.imageUrl.trim();
    return restaurant?.imageUrl ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final url = _url;
    Widget fallback() => Container(
      color: const Color(0xFFEAF2FF),
      alignment: Alignment.center,
      child: const Icon(
        Icons.storefront_rounded,
        color: OxroColors.royalBlue,
        size: 26,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 74,
        height: 74,
        child: url.isEmpty
            ? fallback()
            : url.startsWith('http')
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback(),
              )
            : Image.asset(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback(),
              ),
      ),
    );
  }
}

class _TermsBlock extends StatefulWidget {
  const _TermsBlock({required this.offer});

  final RestaurantOffer offer;

  @override
  State<_TermsBlock> createState() => _TermsBlockState();
}

class _TermsBlockState extends State<_TermsBlock> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          key: ValueKey('offer_terms_${widget.offer.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _open = !_open),
          child: Row(
            children: [
              const Icon(
                Icons.description_outlined,
                size: 13,
                color: OxroColors.muted,
              ),
              const SizedBox(width: 5),
              const Text(
                'Terms & conditions',
                style: TextStyle(
                  color: OxroColors.muted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                _open
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                size: 15,
                color: OxroColors.muted,
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    widget.offer.terms,
                    style: const TextStyle(
                      color: OxroColors.muted,
                      fontSize: 10.5,
                      height: 1.4,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
