import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:oxro/app/data/dining_dates.dart';
import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/food_image.dart';
import 'package:oxro/features/dineout/data/dineout_repo.dart';
import 'package:oxro/features/dineout/data/reservation.dart';
import 'package:oxro/features/dineout/presentation/screens/reservation_success_screen.dart';
import 'package:oxro_pricing/oxro_pricing.dart';

class DineoutDetailScreen extends StatefulWidget {
  const DineoutDetailScreen({super.key, required this.restaurantId});

  final String restaurantId;

  @override
  State<DineoutDetailScreen> createState() => _DineoutDetailScreenState();
}

class _DineoutDetailScreenState extends State<DineoutDetailScreen> {
  static const _navy = Color(0xFF002E69);
  static const _ice = Color(0xFFECF0FF);
  static const _line = Color(0xFFADC6FF);
  static const _green = Color(0xFF15803D);
  static const _gold = Color(0xFFF59E0B);
  static const _ink = Color(0xFF261814);
  static const _muted = Color(0xFF59413A);
  static const _heroAssets = <String, String>{
    'd_verandah': 'assets/dineout/dineout_the_verandah.jpg',
    'd_copper_clay': 'assets/dineout/dineout_saffron_smoke.jpg',
    'd_miso_street': 'assets/dineout/dineout_bamboo_courtyard.jpg',
    'd_filter_room': 'assets/dineout/dineout_basil_bloom.jpg',
    'd_saffron_house': 'assets/dineout/dineout_saffron_smoke.jpg',
    'd_basil_bloom': 'assets/dineout/dineout_basil_bloom.jpg',
  };
  static const _lunchSlots = <String>[
    '12:00 PM',
    '12:30 PM',
    '1:00 PM',
    '1:30 PM',
  ];
  static const _eveningSlots = <String>[
    '7:00 PM',
    '7:30 PM',
    '8:00 PM',
    '8:30 PM',
  ];

  int _adults = 2;
  int _kids = 0;
  int _dayIndex = 0;
  late String _slot;
  bool _highChair = false;
  bool _dinner = true;
  bool _booking = false;
  bool _favorite = false;
  bool _customTime = false;
  int _hour = 8;
  int _minute = 0;
  bool _pm = true;
  final Set<String> _prefs = <String>{};

  DineoutRestaurant? get _restaurant => DineoutRepo.byId(widget.restaurantId);

  List<DiningDate> get _days => threeDays();

  DiningDate get _date => _days[_dayIndex];

  int get _guests => _adults + _kids;

  List<String> get _slots {
    final restaurant = _restaurant;
    if (restaurant == null) return const <String>[];
    final evening = !restaurant.slots.first.contains('AM');
    if (evening == _dinner) return restaurant.slots;
    return _dinner ? _eveningSlots : _lunchSlots;
  }

  String get _customLabel {
    final minute = _minute.toString().padLeft(2, '0');
    return '$_hour:$minute ${_pm ? 'PM' : 'AM'}';
  }

  @override
  void initState() {
    super.initState();
    final restaurant = _restaurant;
    _slot = restaurant?.slots.first ?? '7:30 PM';
    if (restaurant != null) _dinner = !restaurant.slots.first.contains('AM');
  }

  void _pickCustomGuests() {
    int val = _adults > 8 ? _adults : 2;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Guests'),
        content: StatefulBuilder(
          builder: (context, setDialogState) => Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed: () =>
                    setDialogState(() => val = (val - 1).clamp(1, 20)),
              ),
              Expanded(
                child: Text(
                  '$val',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: () =>
                    setDialogState(() => val = (val + 1).clamp(1, 20)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _adults = val;
                _kids = 0;
              });
              Navigator.pop(context);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickCustomSlot() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
    );
    if (picked == null) return;
    setState(() {
      _hour = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
      _minute = picked.minute;
      _pm = picked.period == DayPeriod.pm;
      _customTime = true;
      _slot = _customLabel;
    });
  }

  void _switchSession(bool dinner) {
    if (dinner == _dinner) return;
    setState(() {
      _dinner = dinner;
      _customTime = false;
      _slot = _slots.first;
    });
  }

  void _setCustom(void Function() action) {
    setState(() {
      action();
      _customTime = true;
      _slot = _customLabel;
    });
  }

  Future<void> _share() async {
    final restaurant = _restaurant;
    if (restaurant == null) return;
    await Clipboard.setData(
      ClipboardData(
        text:
            '${restaurant.name} · ${restaurant.cuisineLabel} · '
            '${restaurant.area}\n${restaurant.offerText} — OXRO Dineout',
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Restaurant details copied')));
  }

  Future<void> _book(DineoutRestaurant restaurant) async {
    if (_booking) return;
    setState(() => _booking = true);
    try {
      final reservation = await ReservationService.create(
        restaurantId: restaurant.id,
        restaurantName: restaurant.name,
        restaurantArea: restaurant.area,
        imageUrl: restaurant.imageUrl,
        distanceKm: restaurant.distanceKm,
        guests: _guests,
        slot: _slot,
        date: _date.isoDate,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        OxroPageRoute(
          builder: (_) => ReservationSuccessScreen(reservation: reservation),
        ),
        (route) => route.isFirst,
      );
    } finally {
      if (mounted) setState(() => _booking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final restaurant = _restaurant;
    if (restaurant == null) {
      return const Scaffold(
        body: Center(child: Text('Restaurant unavailable')),
      );
    }
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final gap = context.isShortScreen ? 8.0 : 20.0;
    return Scaffold(
      key: const ValueKey('dineout_detail_screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                key: const ValueKey('dineout_detail_scroll'),
                padding: EdgeInsets.only(
                  bottom: math.max(24, context.isShortScreen ? 8 : 16),
                ),
                children: [
                  _hero(context, restaurant),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.padX,
                      16,
                      context.padX,
                      0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _offerCard(context, restaurant),
                        SizedBox(height: gap),
                        _guestSection(context),
                        SizedBox(height: gap),
                        _dates(),
                        SizedBox(height: gap),
                        _times(reduceMotion),
                        SizedBox(height: gap),
                        _seating(),
                        SizedBox(height: gap),
                        _about(restaurant),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(top: false, child: _footer(context)),
          ],
        ),
      ),
    );
  }

  Widget _hero(BuildContext context, DineoutRestaurant restaurant) {
    final height = context.isShortScreen
        ? 100.0
        : (context.isSmallPhone ? 176.0 : 208.0);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: _navy,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x22002E69),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: height,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _heroImage(restaurant, height),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xBF1D100C), Colors.transparent, _navy],
                      stops: [0, 0.5, 1],
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: [
                      _circle(
                        Icons.arrow_back_rounded,
                        'Back to Dineout',
                        () => Navigator.of(context).maybePop(),
                        key: const ValueKey('dineout_back'),
                      ),
                      const Spacer(),
                      _circle(
                        _favorite ? Icons.favorite : Icons.favorite_border,
                        'Save restaurant',
                        () => setState(() => _favorite = !_favorite),
                        foreground: _favorite ? _gold : Colors.white,
                      ),
                      const SizedBox(width: 6),
                      _circle(Icons.share_outlined, 'Share restaurant', _share),
                    ],
                  ),
                ),
                Positioned(
                  bottom: 10,
                  left: context.padX,
                  right: context.padX,
                  child: Row(
                    children: [
                      Flexible(
                        child: _pill(
                          restaurant.offerText,
                          background: _gold,
                          foreground: _ink,
                          icon: Icons.local_offer_outlined,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _pill(
                        'Open now',
                        background: const Color(0xBF1D100C),
                        foreground: Colors.white,
                        icon: Icons.circle,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(context.padX, 4, context.padX, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _txt(
                        restaurant.name,
                        size: context.font(22),
                        color: Colors.white,
                        weight: FontWeight.w800,
                        lines: 2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _pill(
                      restaurant.rating.toStringAsFixed(1),
                      background: _green,
                      foreground: Colors.white,
                      icon: Icons.star_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                _txt(
                  restaurant.cuisineLabel,
                  size: 12,
                  color: Colors.white70,
                  lines: 1,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: _gold,
                        ),
                        const SizedBox(width: 4),
                        _txt(
                          '${restaurant.area} • ${restaurant.distanceLabel}',
                          size: 11,
                          color: Colors.white70,
                          lines: 1,
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.payments_outlined,
                          size: 14,
                          color: _gold,
                        ),
                        const SizedBox(width: 4),
                        _txt(
                          '${Money.inr(restaurant.costForTwo * 100)} for two',
                          size: 11,
                          color: Colors.white70,
                          lines: 1,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroImage(DineoutRestaurant restaurant, double height) {
    final asset = _heroAssets[restaurant.id];
    Widget fallback = FoodImage(
      imageUrl: restaurant.imageUrl,
      colors: const [Color(0xFFFFE3CB), Color(0xFFFFC79B)],
      icon: Icons.restaurant_outlined,
      width: double.infinity,
      height: height,
      radius: 0,
    );
    if (asset == null) return fallback;
    return Image.asset(
      asset,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  Widget _offerCard(BuildContext context, DineoutRestaurant restaurant) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line.withValues(alpha: 0.6)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x15002E69),
            blurRadius: 18,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            color: _ice,
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 16,
                  backgroundColor: _navy,
                  child: Icon(
                    Icons.local_offer_outlined,
                    size: 16,
                    color: _gold,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _txt(
                        restaurant.offerText,
                        size: context.font(13),
                        weight: FontWeight.w700,
                        lines: 1,
                      ),
                      const SizedBox(height: 2),
                      _txt(
                        'Applied automatically at billing',
                        size: 11,
                        color: _muted,
                        lines: 1,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                _pill('Active', background: _green, foreground: Colors.white),
              ],
            ),
          ),
          if (!context.isShortScreen)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.qr_code_scanner, size: 16, color: _navy),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _txt(
                      'Extra 10% off when paying via OXRO Pay',
                      size: 11,
                      lines: 2,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _pill('PASS', background: const Color(0x4DF59E0B)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _guestSection(BuildContext context) {
    return _section(
      'Guests',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            key: const ValueKey('dineout_guests'),
            width: double.infinity,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _chip(
                  '2 guests',
                  _adults == 2 && _kids == 0,
                  () => setState(() {
                    _adults = 2;
                    _kids = 0;
                  }),
                  key: const ValueKey('dineout_guests_2'),
                ),
                _chip(
                  '6 guests',
                  _adults == 6 && _kids == 0,
                  () => setState(() {
                    _adults = 6;
                    _kids = 0;
                  }),
                  key: const ValueKey('dineout_guests_6'),
                ),
                _chip(
                  _adults != 2 && _adults != 6 ? '$_adults guests' : 'Custom',
                  _adults != 2 && _adults != 6,
                  _pickCustomGuests,
                  key: const ValueKey('dineout_guests_custom'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.group_outlined, size: 18, color: _navy),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _txt('Adults', size: 12, weight: FontWeight.w700, lines: 1),
                    if (!context.isShortScreen)
                      _txt(
                        'Ages 13 or above',
                        size: 11,
                        color: _muted,
                        lines: 1,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _stepper(
                _adults,
                _adults > 1 ? () => setState(() => _adults--) : null,
                _adults < 20 ? () => setState(() => _adults++) : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.face_outlined, size: 18, color: _navy),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _txt(
                          'Kids',
                          size: 12,
                          weight: FontWeight.w700,
                          lines: 1,
                        ),
                        const SizedBox(width: 6),
                        _pill(
                          'Free',
                          background: _green,
                          foreground: Colors.white,
                        ),
                      ],
                    ),
                    if (!context.isShortScreen)
                      _txt(
                        'Under 5 yrs · No cover charge',
                        size: 11,
                        color: _muted,
                        lines: 1,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _stepper(
                _kids,
                _kids > 0 ? () => setState(() => _kids--) : null,
                _kids < 10 ? () => setState(() => _kids++) : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: _chip(
              'Add baby high chair (free) · '
              '${_highChair ? 'Added' : 'Optional'}',
              _highChair,
              () => setState(() => _highChair = !_highChair),
              icon: Icons.child_care_outlined,
            ),
          ),
        ],
      ),
      trailing: _pill('$_guests Guests'),
      divider: false,
    );
  }

  Widget _dates() {
    return _section(
      'Pick a date',
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < _days.length; i++)
              Padding(
                padding: EdgeInsets.only(right: i == _days.length - 1 ? 0 : 6),
                child: _chip(
                  _days[i].chipLabel,
                  _dayIndex == _days[i].offset,
                  () => setState(() => _dayIndex = _days[i].offset),
                  key: ValueKey('dineout_date_${_days[i].offset}'),
                  check: true,
                ),
              ),
          ],
        ),
      ),
      trailing: _pill('3 days'),
    );
  }

  Widget _times(bool reduceMotion) {
    return _section(
      'Pick a time',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _slots.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      right: i == _slots.length - 1 ? 0 : 6,
                    ),
                    child: _chip(
                      _slots[i],
                      !_customTime && _slot == _slots[i],
                      () => setState(() {
                        _customTime = false;
                        _slot = _slots[i];
                      }),
                      key: ValueKey(
                        'dineout_slot_${_slots[i].replaceAll(RegExp('[^0-9]'), '')}',
                      ),
                      check: true,
                    ),
                  ),
                const SizedBox(width: 6),
                _chip(
                  _customTime ? _slot : 'Custom',
                  _customTime,
                  _pickCustomSlot,
                  key: const ValueKey('dineout_slot_custom'),
                  icon: Icons.schedule,
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: Duration(milliseconds: reduceMotion ? 0 : 180),
            curve: Curves.easeOut,
            child: _customTime ? _customTimePanel() : const SizedBox.shrink(),
          ),
        ],
      ),
      trailing: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: _ice,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _chip('Lunch', !_dinner, () => _switchSession(false)),
            const SizedBox(width: 4),
            _chip('Dinner', _dinner, () => _switchSession(true)),
          ],
        ),
      ),
    );
  }

  Widget _customTimePanel() {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _ice.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _txt('Set custom arrival time', size: 12, weight: FontWeight.w700),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _stepper(
                _hour,
                () => _setCustom(() => _hour = _hour == 1 ? 12 : _hour - 1),
                () => _setCustom(() => _hour = _hour == 12 ? 1 : _hour + 1),
              ),
              for (final minute in [0, 15, 30, 45])
                _chip(
                  minute.toString().padLeft(2, '0'),
                  _minute == minute,
                  () => _setCustom(() => _minute = minute),
                ),
              _chip('AM', !_pm, () => _setCustom(() => _pm = false)),
              const SizedBox(width: 4),
              _chip('PM', _pm, () => _setCustom(() => _pm = true)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _seating() {
    return _section(
      'Seating preference',
      Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final entry in const {
            'Window seat': Icons.window_outlined,
            'Outdoor': Icons.deck_outlined,
            'Celebration': Icons.celebration_outlined,
            'Quiet corner': Icons.volume_off_outlined,
          }.entries)
            _chip(
              entry.key,
              _prefs.contains(entry.key),
              () => setState(() {
                if (!_prefs.add(entry.key)) {
                  _prefs.remove(entry.key);
                }
              }),
              icon: entry.value,
            ),
        ],
      ),
      trailing: _txt('Optional', size: 11, color: _muted),
    );
  }

  Widget _about(DineoutRestaurant restaurant) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line.withValues(alpha: 0.6)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x15002E69),
            blurRadius: 18,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _txt('About this place', size: 15, weight: FontWeight.w700),
          const SizedBox(height: 6),
          _txt(
            'A relaxed ${restaurant.cuisineLabel.toLowerCase()} table in '
            '${restaurant.area}. Walk in for a slow meal, or reserve ahead '
            'for dinner with the people who matter.',
            size: 12,
            color: _muted,
            lines: 4,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              _pill('Wood-fired Pizza'),
              _pill('Valet Parking'),
              _pill('Full Bar'),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _ice,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _line.withValues(alpha: 0.6)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, size: 18, color: _navy),
                const SizedBox(width: 8),
                Expanded(
                  child: _txt(
                    'Your table is held for 15 minutes after the reserved '
                    'time.',
                    size: 11,
                    color: _muted,
                    lines: 3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        context.padX,
        10,
        context.padX,
        context.isShortScreen ? 8 : 12,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0x66ADC6FF))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _txt(
                  '$_guests guests • ${_date.chipLabel} • $_slot',
                  size: 12,
                  weight: FontWeight.w800,
                  lines: 1,
                ),
                const SizedBox(height: 2),
                _txt(
                  'Free booking · Instant hold',
                  size: 11,
                  color: _green,
                  lines: 1,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            key: const ValueKey('dineout_book'),
            onTap: () {
              final restaurant = _restaurant;
              if (restaurant != null) _book(restaurant);
            },
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: context.rs(46),
              padding: EdgeInsets.symmetric(horizontal: context.rs(16)),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: OxroColors.buttonBlue,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33002E69),
                    blurRadius: 12,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: _booking
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : _txt(
                      'Confirm Table',
                      size: 13,
                      color: Colors.white,
                      weight: FontWeight.w800,
                      lines: 1,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(
    String title,
    Widget content, {
    Widget? trailing,
    bool divider = true,
  }) {
    final short = MediaQuery.sizeOf(context).height < 640;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (divider) const Divider(color: Color(0x40ADC6FF), height: 1),
        if (divider) SizedBox(height: short ? 6 : 12),
        Row(
          children: [
            Expanded(child: _txt(title, size: 15, weight: FontWeight.w700)),
            ?trailing,
          ],
        ),
        SizedBox(height: short ? 5 : 8),
        content,
      ],
    );
  }

  Widget _stepper(int value, VoidCallback? minus, VoidCallback? plus) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: _line.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepButton(Icons.remove, minus),
          SizedBox(
            width: 30,
            child: _txt(
              '$value',
              size: 14,
              weight: FontWeight.w700,
              align: TextAlign.center,
            ),
          ),
          _stepButton(Icons.add, plus, dark: true),
        ],
      ),
    );
  }

  Widget _stepButton(IconData icon, VoidCallback? tap, {bool dark = false}) {
    return Material(
      color: dark ? _navy : _ice,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: tap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 30,
          height: 30,
          child: Icon(
            icon,
            size: 17,
            color: tap == null ? Colors.grey : (dark ? Colors.white : _navy),
          ),
        ),
      ),
    );
  }

  Widget _chip(
    String label,
    bool selected,
    VoidCallback tap, {
    Key? key,
    IconData? icon,
    bool check = false,
  }) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        key: key,
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: tap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? _navy : Colors.white,
              border: Border.all(
                color: selected ? _navy : _line.withValues(alpha: 0.7),
              ),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 14, color: selected ? Colors.white : _navy),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: _txt(
                    label,
                    size: 11,
                    color: selected ? Colors.white : _navy,
                    weight: FontWeight.w600,
                    align: TextAlign.center,
                    lines: 1,
                  ),
                ),
                if (selected && check) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.check, size: 12, color: Colors.white),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(
    String label, {
    Color background = _ice,
    Color foreground = _navy,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: _txt(
              label,
              size: 11,
              color: foreground,
              weight: FontWeight.w700,
              lines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _circle(
    IconData icon,
    String label,
    VoidCallback tap, {
    Key? key,
    Color foreground = Colors.white,
  }) {
    return Tooltip(
      message: label,
      child: Material(
        key: key,
        color: _navy.withValues(alpha: 0.8),
        shape: const CircleBorder(side: BorderSide(color: Colors.white24)),
        child: InkWell(
          onTap: tap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, size: 18, color: foreground),
          ),
        ),
      ),
    );
  }

  Widget _txt(
    String text, {
    double size = 13,
    Color color = _ink,
    FontWeight weight = FontWeight.w400,
    int? lines,
    TextAlign? align,
  }) {
    return Text(
      text,
      maxLines: lines,
      overflow: lines == null ? null : TextOverflow.ellipsis,
      textAlign: align,
      style: TextStyle(
        fontSize: size,
        color: color,
        fontWeight: weight,
        height: 1.3,
      ),
    );
  }
}
