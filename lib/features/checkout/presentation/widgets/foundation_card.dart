import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';

/// OXRO Foundation donation card — optional, customer-picked amount.
/// Donation is kept completely separate from the delivery partner tip.
/// Reference: premium burgundy + gold, cream/ivory surface.
class OxroFoundationCard extends StatefulWidget {
  const OxroFoundationCard({
    super.key,
    this.mealsServed = '100+',
    this.childrenSupported = '500+',
    this.donationPercent = '100%',
  });

  /// Placeholder impact figure — replace with verified data when available.
  final String mealsServed;

  /// Placeholder impact figure — replace with verified data when available.
  final String childrenSupported;

  /// Placeholder impact figure — replace with verified data when available.
  final String donationPercent;

  @override
  State<OxroFoundationCard> createState() => _OxroFoundationCardState();
}

class _OxroFoundationCardState extends State<OxroFoundationCard> {
  static const _presets = [20, 30, 40, 50];

  Future<void> _openCustom() async {
    final current = PaymentStore.instance.donation;
    final custom = current > 0 && !_presets.contains(current) ? current : 0;
    final amount = await showDialog<int>(
      context: context,
      builder: (_) => _FoundationAmountDialog(initial: custom),
    );
    if (amount == null || !mounted) return;
    HapticFeedback.selectionClick();
    PaymentStore.instance.setDonationPaise(amount * 100);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pay = PaymentStore.instance;
    final donated = pay.donation;
    final custom = donated > 0 && !_presets.contains(donated);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final d = reduce ? Duration.zero : const Duration(milliseconds: 220);

    return Container(
      key: const ValueKey('foundation_card'),
      padding: const EdgeInsets.all(2.2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF7E7B8),
            Color(0xFFD9A84E),
            Color(0xFF8A5A18),
            Color(0xFFE6C79C),
          ],
          stops: [0.0, 0.35, 0.7, 1.0],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33D9A84E),
            blurRadius: 18,
            offset: Offset(0, 6),
            spreadRadius: -2,
          ),
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: OxroColors.premiumCream,
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        padding: EdgeInsets.fromLTRB(
          context.rs(12),
          context.rs(10),
          context.rs(12),
          context.rs(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top: logo + tagline (left) · child photo (right)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _heartMark(),
                          SizedBox(width: context.rs(8)),
                          Container(
                            width: 2,
                            height: context.rs(34),
                            color: const Color(0xFFD9A84E),
                          ),
                          SizedBox(width: context.rs(8)),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'OXRO',
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: context.font(23),
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                    height: 1.0,
                                    color: OxroColors.premiumBurgundy,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Foundation',
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: context.font(13),
                                    fontWeight: FontWeight.w800,
                                    color: OxroColors.premiumInk,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Together, we can bring smiles, hope and a better '
                        'tomorrow.',
                        style: TextStyle(
                          fontSize: context.font(11),
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF5A4A42),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: context.rs(8)),
                _childArt(),
              ],
            ),
            const SizedBox(height: 10),
            _impactStrip(),
            const SizedBox(height: 10),
            // Amount selection
            Row(
              children: [
                for (final r in _presets) ...[
                  Expanded(
                    child: _amountChip(
                      key: ValueKey('foundation_amount_$r'),
                      label: '₹$r',
                      selected: donated == r,
                      burgundyText: false,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        pay.setDonationPaise(donated == r ? 0 : r * 100);
                        setState(() {});
                      },
                      animDuration: d,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  flex: 2,
                  child: _amountChip(
                    key: const ValueKey('foundation_custom'),
                    label: custom ? '₹$donated' : 'Custom',
                    selected: custom,
                    burgundyText: true,
                    pencil: true,
                    onTap: _openCustom,
                    animDuration: d,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _heartMark() {
    return SizedBox(
      width: 52,
      height: 46,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Icon(Icons.favorite, size: 44, color: OxroColors.premiumWine),
          Positioned(
            bottom: 2,
            child: Container(
              width: 30,
              height: 3,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0x00D9A84E),
                    Color(0xFFE6C79C),
                    Color(0x00D9A84E),
                  ],
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _childArt() {
    return SizedBox(
      width: context.rs(112),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              'assets/images/foundation_meal.png',
              width: context.rs(112),
              height: context.rs(96),
              fit: BoxFit.cover,
              // Show the boy, not the banner text on the left side.
              alignment: const Alignment(0.42, -0.08),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  'Your Support Feeds Hope',
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.font(10.5),
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    color: OxroColors.premiumBurgundy,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.favorite_border,
                size: 11,
                color: OxroColors.premiumWine,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _impactStrip() {
    final stats = [
      (Icons.soup_kitchen, widget.mealsServed, 'Meals Served'),
      (Icons.face, widget.childrenSupported, 'Children Supported'),
      (Icons.volunteer_activism, widget.donationPercent, 'Your Donation Helps'),
    ];
    return Container(
      key: const ValueKey('foundation_impact_strip'),
      padding: EdgeInsets.symmetric(
        horizontal: context.rs(8),
        vertical: context.rs(8),
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFD9A84E).withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            Expanded(child: _statCell(stats[i])),
            if (i != stats.length - 1)
              Container(
                width: 1.4,
                height: context.rs(34),
                color: const Color(0xFFD9A84E),
              ),
          ],
        ],
      ),
    );
  }

  Widget _statCell((IconData, String, String) stat) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: context.rs(30),
          height: context.rs(30),
          decoration: const BoxDecoration(
            color: OxroColors.premiumBurgundy,
            shape: BoxShape.circle,
          ),
          child: Icon(stat.$1, size: context.rs(16), color: Colors.white),
        ),
        SizedBox(width: context.rs(5)),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stat.$2,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.font(13),
                  fontWeight: FontWeight.w900,
                  height: 1.0,
                  color: OxroColors.premiumBurgundy,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                stat.$3,
                maxLines: 2,
                style: TextStyle(
                  fontSize: context.font(7.4),
                  height: 1.15,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF6F5A50),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _amountChip({
    required Key key,
    required String label,
    required bool selected,
    required bool burgundyText,
    required VoidCallback onTap,
    required Duration animDuration,
    bool pencil = false,
  }) {
    final fore = selected
        ? Colors.white
        : (burgundyText ? OxroColors.premiumBurgundy : OxroColors.premiumInk);
    return GestureDetector(
      key: key,
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: animDuration,
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    OxroColors.premiumWine,
                    OxroColors.premiumBurgundy,
                    OxroColors.premiumDeep,
                  ],
                )
              : null,
          color: selected ? null : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? const Color(0xFFF7E7B8) : const Color(0xFFD9A84E),
            width: selected ? 1.6 : 1.4,
          ),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x66D9A84E),
                    blurRadius: 12,
                    spreadRadius: 0.5,
                  ),
                ]
              : const [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (pencil) ...[
              Icon(Icons.edit, size: 13, color: fore),
              const SizedBox(width: 3),
            ],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: fore,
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

class _FoundationAmountDialog extends StatefulWidget {
  const _FoundationAmountDialog({required this.initial});

  final int initial;

  @override
  State<_FoundationAmountDialog> createState() =>
      _FoundationAmountDialogState();
}

class _FoundationAmountDialogState extends State<_FoundationAmountDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initial > 0 ? '${widget.initial}' : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _apply() {
    final value = int.tryParse(_controller.text.trim()) ?? 0;
    if (value < 1 || value > 2000) {
      setState(() => _error = 'Enter an amount between ₹1 and ₹2000');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const ValueKey('foundation_custom_dialog'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: OxroColors.premiumCream,
      title: const Text(
        'Support OXRO Foundation',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: OxroColors.premiumBurgundy,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your contribution supports meals for children.',
            style: TextStyle(fontSize: 12, color: OxroColors.premiumMuted),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('foundation_custom_field'),
            controller: _controller,
            autofocus: true,
            cursorColor: OxroColors.premiumBurgundy,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _apply(),
            decoration: InputDecoration(
              prefixText: '₹ ',
              hintText: 'Enter amount',
              errorText: _error,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFD9A84E)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: OxroColors.premiumBurgundy,
                  width: 1.6,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(color: OxroColors.premiumMuted),
          ),
        ),
        FilledButton(
          key: const ValueKey('foundation_custom_apply'),
          onPressed: _apply,
          style: FilledButton.styleFrom(
            backgroundColor: OxroColors.premiumBurgundy,
            foregroundColor: Colors.white,
          ),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
