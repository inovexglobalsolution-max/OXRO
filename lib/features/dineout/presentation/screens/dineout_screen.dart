import 'dart:async';
import 'package:flutter/material.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/filter_chip_row.dart';
import 'package:oxro/features/dineout/data/dineout_repo.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/dineout_detail_screen.dart';
import 'package:oxro/features/dineout/presentation/screens/reservations_screen.dart';
import 'package:oxro/features/dineout/presentation/widgets/dineout_card.dart';

class DineoutScreen extends StatefulWidget {
  const DineoutScreen({super.key});

  @override
  State<DineoutScreen> createState() => _DineoutScreenState();
}

class _DineoutScreenState extends State<DineoutScreen>
    with TickerProviderStateMixin {
  final _search = TextEditingController();
  String _cuisine = 'All';
  String _query = '';
  late final PageController _carouselController;
  late final Timer _carouselTimer;
  int _currentSlide = 0;

  @override
  void initState() {
    super.initState();
    _carouselController = PageController(viewportFraction: 0.88);
    _carouselTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted && DineoutRepo.all.isNotEmpty) {
        final next = (_currentSlide + 1) % DineoutRepo.all.take(10).length;
        setState(() => _currentSlide = next);
        _carouselController.animateToPage(
          next,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _carouselTimer.cancel();
    _carouselController.dispose();
    super.dispose();
  }

  List<DineoutRestaurant> get _results =>
      DineoutRepo.filter(cuisine: _cuisine, query: _query);

  void _open(DineoutRestaurant r) {
    pushScreen(context, DineoutDetailScreen(restaurantId: r.id));
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Scaffold(
      key: const ValueKey('dineout_screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          key: const ValueKey('dineout_scroll'),
          slivers: [
            SliverToBoxAdapter(child: _header(context)),
            SliverToBoxAdapter(child: _hero(context)),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(context.padX, 14, context.padX, 0),
                child: TextField(
                  key: const ValueKey('dineout_search'),
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search restaurants, cuisines or areas',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: OxroColors.muted,
                    ),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            key: const ValueKey('dineout_search_clear'),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                    filled: true,
                    fillColor: OxroColors.pageBg,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: FilterChipRow(
                  key: const ValueKey('dineout_filters'),
                  padding: EdgeInsets.symmetric(horizontal: context.padX),
                  chips: [
                    for (final c in DineoutRepo.cuisines)
                      OxroFilterChip(
                        key: ValueKey('dineout_filter_$c'),
                        label: c,
                        selected: _cuisine == c,
                        onTap: () => setState(() => _cuisine = c),
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(context.padX, 18, context.padX, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _cuisine == 'All' ? 'Top tables near you' : _cuisine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.font(15),
                          fontWeight: FontWeight.w900,
                          color: OxroColors.charcoal,
                        ),
                      ),
                    ),
                    Text(
                      '${results.length} places',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: OxroColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (results.isEmpty)
              SliverToBoxAdapter(child: _empty(context))
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(context.padX, 0, context.padX, 24),
                sliver: SliverList.separated(
                  itemCount: results.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, i) => DineoutCard(
                    restaurant: results[i],
                    onTap: () => _open(results[i]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(context.padX, 10, context.padX, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: OxroColors.charcoal,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              'Dineout',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.font(21),
                fontWeight: FontWeight.w900,
                color: OxroColors.charcoal,
                letterSpacing: -0.4,
              ),
            ),
          ),
          Builder(
            builder: (context) {
              final pillText = MediaQuery.sizeOf(context).width >= 380;
              return Container(
                padding: EdgeInsets.symmetric(
                  horizontal: pillText ? 12 : 9,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: OxroColors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.table_restaurant_outlined,
                      size: 21,
                      color: OxroColors.primary,
                    ),
                    if (pillText) ...[
                      const SizedBox(width: 6),
                      const Text(
                        'Book a table',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: OxroColors.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 6),
          ListenableBuilder(
            listenable: ReservationStore.instance,
            builder: (context, _) {
              final count = ReservationStore.instance.activeCount;
              final wide = MediaQuery.sizeOf(context).width >= 380;
              return Material(
                color: OxroColors.pageBg,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  key: const ValueKey('dineout_my_bookings'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => pushScreen(context, const ReservationsScreen()),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.receipt_long_rounded,
                          size: 24,
                          color: OxroColors.charcoal,
                        ),
                        if (wide) ...[
                          const SizedBox(width: 6),
                          const Text(
                            'My reservations',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: OxroColors.charcoal,
                            ),
                          ),
                        ],
                        if (count > 0) ...[
                          const SizedBox(width: 5),
                          Container(
                            key: const ValueKey('dineout_bookings_count'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: OxroColors.royalBlue,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$count',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                height: 1.1,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final slides = DineoutRepo.all.take(10).toList();
    return SizedBox(
      key: const ValueKey('dineout_hero'),
      height: context.rs(190),
      child: PageView.builder(
        controller: _carouselController,
        itemCount: slides.isEmpty ? 1 : slides.length,
        itemBuilder: (context, i) {
          final r = slides.isEmpty ? null : slides[i];
          return GestureDetector(
            onTap: r == null ? null : () => _open(r),
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: context.rs(6)),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                image: DecorationImage(
                  image: AssetImage(
                    r?.imageUrl ?? 'assets/images/foundation_meal.png',
                  ),
                  fit: BoxFit.cover,
                ),
              ),
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Container(
                      padding: EdgeInsets.all(context.rs(12)),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withValues(alpha: 0.6),
                            Colors.transparent,
                          ],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r?.name ?? 'Restaurant',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                              letterSpacing: -0.2,
                            ),
                          ),
                          if (r?.cuisines.isNotEmpty ?? false)
                            Text(
                              r!.cuisineLabel,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 8,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (int i = 0; i < 10; i++)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: _currentSlide == i
                                  ? Colors.orange
                                  : Colors.white.withValues(alpha: 0.5),
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _empty(BuildContext context) {
    return Padding(
      key: const ValueKey('dineout_empty'),
      padding: EdgeInsets.fromLTRB(context.padX, 36, context.padX, 48),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: OxroColors.pageBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search_off_rounded,
              size: 28,
              color: OxroColors.muted,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'No tables match that search',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: OxroColors.charcoal,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Try another cuisine or area.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: OxroColors.muted),
          ),
        ],
      ),
    );
  }
}
