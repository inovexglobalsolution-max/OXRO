import 'dart:async';

import 'package:flutter/material.dart';

import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/filter_chip_row.dart';
import 'package:oxro/features/dineout/data/dineout_repo.dart';
import 'package:oxro/features/dineout/presentation/screens/dineout_detail_screen.dart';
import 'package:oxro/features/dineout/presentation/screens/reservations_screen.dart';
import 'package:oxro/features/dineout/presentation/widgets/dineout_card.dart';
import 'package:oxro/features/dineout/presentation/widgets/dining_ui.dart';

class DineoutScreen extends StatefulWidget {
  const DineoutScreen({super.key});

  @override
  State<DineoutScreen> createState() => _DineoutScreenState();
}

class _DineoutScreenState extends State<DineoutScreen>
    with SingleTickerProviderStateMixin {
  final _search = TextEditingController();
  String _cuisine = 'All';
  String _query = '';
  late final PageController _carouselController;
  Timer? _carouselTimer;
  int _currentSlide = 0;
  bool _reduced = false;
  late final AnimationController _pulse;

  static const _navy = Color(0xff002e69);
  static const _ice = Color(0xffecf0ff);
  static const _gold = Color(0xfff59e0b);
  static const _green = Color(0xff15803d);
  static const _ink = Color(0xff261814);
  static const _assets = 'assets/dineout/';

  static const _promos = <List<String>>[
    [
      'banner_oxro_prime.jpg',
      'OXRO DINING PASS',
      'Extra 10% Off',
      'Pay via OXRO Pay for Extra savings',
    ],
    [
      'dineout_basil_bloom.jpg',
      'TONIGHT SPECIAL',
      '0 Booking Fee',
      'Instant hold � Custom timings',
    ],
    [
      'dineout_saffron_smoke.jpg',
      'GROUP FEAST',
      'Up to 25% Off',
      '6+ guest tables � Priority seating',
    ],
  ];

  List<DineoutRestaurant> get _results =>
      DineoutRepo.filter(cuisine: _cuisine, query: _query);

  @override
  void initState() {
    super.initState();
    _carouselController = PageController();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _startTimer();
  }

  @override
  void dispose() {
    _carouselTimer?.cancel();
    _pulse.dispose();
    _search.dispose();
    _carouselController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _carouselTimer?.cancel();
    if (_reduced) return;
    _carouselTimer = Timer.periodic(const Duration(milliseconds: 3800), (_) {
      if (mounted && _carouselController.hasClients) {
        _go((_currentSlide + 1) % _promos.length);
      }
    });
  }

  void _go(int i) {
    if (!_carouselController.hasClients) return;
    _carouselController.animateToPage(
      i,
      duration: Duration(milliseconds: _reduced ? 1 : 420),
      curve: const Cubic(.22, 1, .36, 1),
    );
  }

  Text _text(
    String s, {
    double size = 13,
    Color color = _ink,
    FontWeight weight = FontWeight.w400,
    int? lines,
  }) {
    return Text(
      s,
      maxLines: lines,
      overflow: lines != null ? TextOverflow.ellipsis : null,
      style: TextStyle(
        fontSize: size,
        color: color,
        fontWeight: weight,
        height: 1.3,
      ),
    );
  }

  Widget _circle(IconData icon, VoidCallback tap, {bool pale = true}) {
    return Tooltip(
      message: 'Dineout',
      child: Material(
        color: pale ? _ice : Colors.white.withValues(alpha: 0.15),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: tap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, size: 17, color: pale ? _navy : Colors.white),
          ),
        ),
      ),
    );
  }

  Widget _carousel() {
    return Container(
      key: const ValueKey('dineout_hero'),
      height: 160,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white24),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _carouselController,
            itemCount: _promos.length,
            onPageChanged: (i) => setState(() => _currentSlide = i),
            itemBuilder: (context, i) {
              final p = _promos[i];
              return Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset('$_assets${p[0]}', fit: BoxFit.cover),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xe61d100c),
                          const Color(0x8c1d100c),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.55, 1.0],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: [_gold, _green, _ice][i],
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: _text(
                            p[1],
                            size: 11,
                            color: i == 1
                                ? Colors.white
                                : i == 2
                                ? _navy
                                : _ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _text(
                          p[2],
                          size: 22,
                          color: Colors.white,
                          weight: FontWeight.w700,
                        ),
                        const SizedBox(height: 4),
                        _text(p[3], size: 12, color: Colors.white, lines: 1),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          Positioned(
            bottom: 10,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: const BoxDecoration(
                  color: Color(0x8c1d100c),
                  borderRadius: BorderRadius.all(Radius.circular(99)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (int i = 0; i < _promos.length; i++)
                      GestureDetector(
                        onTap: () {
                          _go(i);
                          _startTimer();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 2,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            height: 6,
                            width: i == _currentSlide ? 24 : 8,
                            decoration: BoxDecoration(
                              color: i == _currentSlide
                                  ? _gold
                                  : Colors.white38,
                              borderRadius: BorderRadius.circular(99),
                            ),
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
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xff002e69),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x22002e69),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -48,
            right: -40,
            child: Container(
              width: 176,
              height: 176,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.1),
              ),
            ),
          ),
          Positioned(
            bottom: -80,
            left: -48,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _circle(
                      Icons.arrow_back_rounded,
                      () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: _text(
                                  'Dineout',
                                  size: context.isSmallPhone ? 18 : 22,
                                  color: Colors.white,
                                  weight: FontWeight.w700,
                                  lines: 1,
                                ),
                              ),
                              if (!context.isSmallPhone) ...[
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: const BoxDecoration(
                                      color: Color(0xffecf0ff),
                                      borderRadius: BorderRadius.all(
                                        Radius.circular(99),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        ScaleTransition(
                                          scale: Tween<double>(
                                            begin: 1,
                                            end: 1.35,
                                          ).animate(_pulse),
                                          child: const CircleAvatar(
                                            radius: 3,
                                            backgroundColor: Color(0xff15803d),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        _text(
                                          'TABLES',
                                          size: 11,
                                          color: Color(0xff002e69),
                                          weight: FontWeight.w600,
                                          lines: 1,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          _text(
                            'Reserve top tables in Chennai & Salem',
                            size: 12,
                            color: Colors.white70,
                            lines: 1,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _circle(
                      Icons.table_restaurant_outlined,
                      () => pushScreen(context, const ReservationsScreen()),
                    ),
                    const SizedBox(width: 4),
                    _circle(
                      Icons.receipt_long_outlined,
                      () => _toast(
                        'Pay dining bills via OXRO Pay for extra 10% off',
                      ),
                      pale: false,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('dineout_search'),
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xff261814),
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search restaurants, cuisines or area...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: Color(0xff59413a),
                      fontWeight: FontWeight.w400,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Color(0xff002e69),
                      size: 20,
                    ),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            key: const ValueKey('dineout_search_clear'),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close, size: 18),
                          ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0xfff59e0b)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _carousel(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filtersRow() {
    return FilterChipRow(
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
    );
  }

  Widget _empty() {
    return Padding(
      key: const ValueKey('dineout_empty'),
      padding: EdgeInsets.fromLTRB(context.padX, 36, context.padX, 48),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xffecf0ff),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search_off_rounded,
              size: 28,
              color: Color(0xff002e69),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'No tables match that search',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xff261814),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Try another cuisine or area.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Color(0xff59413a)),
          ),
        ],
      ),
    );
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: _navy,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 2600),
        ),
      );
  }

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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: CustomScrollView(
              key: const ValueKey('dineout_scroll'),
              slivers: [
                SliverToBoxAdapter(child: _header(context)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.padX,
                      14,
                      context.padX,
                      0,
                    ),
                    child: _filtersRow(),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.padX,
                      12,
                      context.padX,
                      8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _cuisine == 'All'
                                ? 'Top tables near you'
                                : _cuisine,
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
                  SliverToBoxAdapter(child: _empty())
                else
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      context.padX,
                      0,
                      context.padX,
                      DiningTokens.scrollBottom(context),
                    ),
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
        ),
      ),
    );
  }
}
