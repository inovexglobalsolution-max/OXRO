import 'package:flutter/material.dart';

import 'package:oxro/app/repositories/restaurant_repo.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';

/// Backend-powered "Discover Stores" rail for the home feed.
/// Data source: `GET /restaurants` (same catalogue as the app listing).
/// Loading / error / empty states handled inline.
class DiscoverStoresSection extends StatefulWidget {
  const DiscoverStoresSection({super.key, required this.onOpen});

  /// Opens the store details page for a store id (`RestaurantScreen`).
  final void Function(String storeId) onOpen;

  @override
  State<DiscoverStoresSection> createState() => _DiscoverStoresSectionState();
}

enum _StoresState { loading, ready, empty, error }

class _DiscoverStoresSectionState extends State<DiscoverStoresSection> {
  List<DiscoverStore> _stores = const [];
  _StoresState _state = _StoresState.loading;
  final _repo = RestaurantRepo();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _state = _StoresState.loading);
    try {
      final stores = await _repo.fetchRestaurants();
      if (!mounted) return;
      setState(() {
        _stores = stores.take(10).toList(growable: false);
        _state = _stores.isEmpty ? _StoresState.empty : _StoresState.ready;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _state = _StoresState.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('discover_stores_section'),
      padding: EdgeInsets.fromLTRB(context.padX, 18, context.padX, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Discover Stores',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: OxroColors.charcoal,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Handpicked kitchens near you',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: OxroColors.muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (_state == _StoresState.error)
                TextButton(
                  key: const ValueKey('discover_stores_retry'),
                  onPressed: _load,
                  child: const Text(
                    'Retry',
                    style: TextStyle(
                      color: OxroColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 148,
            child: switch (_state) {
              _StoresState.loading => _buildLoading(),
              _StoresState.error => _buildError(),
              _StoresState.empty => _buildEmpty(),
              _StoresState.ready => _buildRail(),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return ListView.separated(
      key: const ValueKey('discover_stores_loading'),
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 6,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (_, _) => Container(
        width: 168,
        decoration: BoxDecoration(
          color: const Color(0xFFF0F3F7),
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, color: OxroColors.muted),
          const SizedBox(height: 6),
          const Text(
            'Could not load stores',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: OxroColors.muted,
            ),
          ),
          TextButton(
            key: const ValueKey('discover_stores_retry_inline'),
            onPressed: _load,
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return const Center(
      key: ValueKey('discover_stores_empty'),
      child: Text(
        'No stores available right now',
        style: TextStyle(
          fontSize: 12.5,
          color: OxroColors.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildRail() {
    return ListView.separated(
      key: const ValueKey('discover_stores_rail'),
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.only(right: context.padX),
      itemCount: _stores.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (context, i) {
        final store = _stores[i];
        return _DiscoverCard(
          key: ValueKey('discover_store_card_${store.id}'),
          store: store,
          onTap: () => widget.onOpen(store.id),
        );
      },
    );
  }
}

class _DiscoverCard extends StatelessWidget {
  const _DiscoverCard({super.key, required this.store, required this.onTap});

  final DiscoverStore store;
  final VoidCallback onTap;

  static const _palette = [
    [Color(0xFFFFE3CB), Color(0xFFFFC79B)],
    [Color(0xFFE2F0E4), Color(0xFFB7DCC2)],
    [Color(0xFFE4E0FF), Color(0xFFC5BDF5)],
    [Color(0xFFFFE0E6), Color(0xFFFFB8C9)],
    [Color(0xFFE0F2FF), Color(0xFFB7DEFC)],
  ];

  @override
  Widget build(BuildContext context) {
    final colors = _palette[store.id.hashCode.abs() % _palette.length];
    final initial = store.name.trim().isEmpty
        ? 'S'
        : store.name.trim()[0].toUpperCase();
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 172,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: OxroColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    initial,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: OxroColors.charcoal,
                    ),
                  ),
                ),
                const Spacer(),
                if (store.rating > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5EC),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 12,
                          color: Color(0xFF1B7A3E),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          store.rating.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1B7A3E),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              store.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: OxroColors.charcoal,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              store.cuisines.isEmpty
                  ? 'Multi-cuisine'
                  : store.cuisines.join(' • '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                color: OxroColors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Spacer(),
            Row(
              children: [
                if (store.etaMinutes > 0) ...[
                  const Icon(
                    Icons.schedule_rounded,
                    size: 12,
                    color: OxroColors.muted,
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    fit: FlexFit.loose,
                    child: Text(
                      '${store.etaMinutes} min',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: OxroColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                if (store.distanceLabel.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.place_outlined,
                    size: 12,
                    color: OxroColors.muted,
                  ),
                  const SizedBox(width: 2),
                  Flexible(
                    fit: FlexFit.loose,
                    child: Text(
                      store.distanceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: OxroColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
