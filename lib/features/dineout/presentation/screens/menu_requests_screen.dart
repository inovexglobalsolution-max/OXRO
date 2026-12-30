import 'package:flutter/material.dart';

import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/features/dineout/data/dining_requests.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/widgets/dining_ui.dart';

class MenuRequestsScreen extends StatefulWidget {
  const MenuRequestsScreen({
    super.key,
    required this.reservation,
    this.onSaved,
  });

  final Reservation reservation;
  final VoidCallback? onSaved;

  @override
  State<MenuRequestsScreen> createState() => _MenuRequestsScreenState();
}

class _MenuRequestsScreenState extends State<MenuRequestsScreen> {
  static const _tags = [
    'Anniversary',
    'Birthday',
    'Vegetarian Only',
    'Nut Allergy',
    'Quiet Corner',
  ];
  static const _dishes = <int, List<_Dish>>{
    0: [
      _Dish(
        'Pepper Prawn Roast',
        '₹640',
        'Crisp curry leaves, Tellicherry pepper',
        'assets/food/seafood.jpg',
      ),
      _Dish(
        'Lotus Stem Chaat',
        '₹420',
        'Tamarind glaze, whipped curd, pomegranate',
        'assets/food/salad.jpg',
      ),
    ],
    1: [
      _Dish(
        'Appam & Ishtu',
        '₹560',
        'Fermented hoppers, coconut stew',
        'assets/food/curry.jpg',
      ),
    ],
    2: [
      _Dish(
        'Filter Kaapi Tiramisu',
        '₹390',
        'Chicory mascarpone, roasted cocoa',
        'assets/food/dessert.jpg',
      ),
    ],
  };

  int _tab = 0;
  late final Set<String> _selectedTags;
  late final TextEditingController _note;
  String? _dish;

  @override
  void initState() {
    super.initState();
    final store = DiningRequestStore.instance;
    _selectedTags = Set<String>.from(store.tags);
    _note = TextEditingController(text: store.note);
    _dish = store.dish;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _save() {
    DiningRequestStore.instance.save(
      dish: _dish,
      tags: _selectedTags,
      note: _note.text,
    );
    widget.onSaved?.call();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reservation;
    return Scaffold(
      backgroundColor: DiningTokens.surface,
      appBar: AppBar(
        backgroundColor: DiningTokens.primary,
        foregroundColor: Colors.white,
        title: Text('Menu & Requests', style: DiningTokens.title(Colors.white)),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                context.padX,
                12,
                context.padX,
                DiningTokens.scrollBottom(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DiningHeader(
                    title: 'Menu & Requests',
                    subtitle: '${r.restaurantName} · ${r.dateLabel}, ${r.slot}',
                    onBack: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          "Chef's Evening Menu",
                          style: DiningTokens.title(),
                        ),
                      ),
                      Text('Pre-order optional', style: DiningTokens.label()),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: DiningTokens.surfaceLow,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: DiningTokens.outline),
                    ),
                    child: Row(
                      children: [
                        for (final entry in {
                          'Starters': 0,
                          'Mains': 1,
                          'Desserts': 2,
                        }.entries)
                          Expanded(
                            child: InkWell(
                              onTap: () => setState(() => _tab = entry.value),
                              borderRadius: BorderRadius.circular(99),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: _tab == entry.value
                                      ? DiningTokens.primary
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  entry.key,
                                  style: DiningTokens.label(
                                    _tab == entry.value
                                        ? Colors.white
                                        : DiningTokens.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final dish in _dishes[_tab] ?? const <_Dish>[]) ...[
                    _DishCard(
                      dish: dish,
                      selected: _dish == dish.title,
                      onTap: () => setState(() => _dish = dish.title),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Special Requests & Dietary Notes',
                    style: DiningTokens.title(),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(
                        DiningTokens.radiusXl,
                      ),
                      border: Border.all(color: DiningTokens.outline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('QUICK TAGS', style: DiningTokens.label()),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final tag in _tags)
                              DiningChoicePill(
                                label: tag,
                                selected: _selectedTags.contains(tag),
                                onTap: () => setState(() {
                                  if (!_selectedTags.remove(tag)) {
                                    _selectedTags.add(tag);
                                  }
                                }),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'NOTE FOR THE KITCHEN',
                          style: DiningTokens.label(),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _note,
                          maxLines: 2,
                          style: DiningTokens.body(DiningTokens.onSurface),
                          decoration: InputDecoration(
                            hintText: 'Allergies, seating or celebration note',
                            hintStyle: DiningTokens.bodySmall(),
                            filled: true,
                            fillColor: DiningTokens.surfaceLow,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: DiningTokens.outline,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  DiningPrimaryButton(
                    key: const ValueKey('menu_requests_save'),
                    label: 'Save & Return',
                    trailing: Icons.check,
                    onTap: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dish {
  const _Dish(this.title, this.price, this.description, this.image);

  final String title;
  final String price;
  final String description;
  final String image;
}

class _DishCard extends StatelessWidget {
  const _DishCard({
    required this.dish,
    required this.selected,
    required this.onTap,
  });

  final _Dish dish;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(DiningTokens.radiusXl),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DiningTokens.radiusXl),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DiningTokens.radiusXl),
            border: Border.all(
              color: selected ? DiningTokens.primary : DiningTokens.outline,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  dish.image,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 64,
                    height: 64,
                    color: DiningTokens.surfaceLow,
                    child: const Icon(Icons.restaurant),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dish.title,
                      style: DiningTokens.title(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dish.description,
                      style: DiningTokens.bodySmall(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dish.price,
                      style: DiningTokens.label(DiningTokens.accent),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                color: selected ? DiningTokens.primary : DiningTokens.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
