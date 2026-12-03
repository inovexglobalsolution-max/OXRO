import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';

const _fNavy = Color(0xFF002E69);
const _fIce = Color(0xFFECF0FF);
const _fBorder = Color(0xFFADC6FF);
const _fInk = Color(0xFF261814);
const _fMuted = Color(0xFF59413A);
const _fRust = Color(0xFF9B2F00);
const _fAmber = Color(0xFFD97706);
const _fGreen = Color(0xFF15803D);

/// OXRO Foundation donation card — optional, customer-picked amount.
/// Donation is kept completely separate from the delivery partner tip.
/// Visual source: reference checkout_page.dart (logo, children image, stats).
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
    final d = reduce ? Duration.zero : const Duration(milliseconds: 180);

    return Container(
      key: const ValueKey('foundation_card'),
      padding: EdgeInsets.all(context.rs(16)),
      decoration: BoxDecoration(
        color: Colors.white,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_fIce, Colors.white],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _fBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10002E69),
            blurRadius: 24,
            spreadRadius: -8,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.asset(
                            'assets/checkout/oxro_logo.png',
                            width: context.rs(40),
                            height: context.rs(40),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => ColoredBox(
                              color: _fIce,
                              child: SizedBox(
                                width: context.rs(40),
                                height: context.rs(40),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: context.rs(8)),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'OXRO',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: context.font(18),
                                  fontWeight: FontWeight.w600,
                                  color: _fNavy,
                                ),
                              ),
                              Text(
                                'Foundation',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: context.font(12),
                                  fontWeight: FontWeight.w400,
                                  color: _fMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: context.rs(8)),
                    Text(
                      'Together, we can bring smiles, hope and a better '
                      'tomorrow.',
                      maxLines: 3,
                      style: TextStyle(
                        fontSize: context.font(12),
                        height: 1.35,
                        color: _fInk,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: context.rs(8)),
              SizedBox(
                width: context.rs(88),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/checkout/foundation_children.png',
                        width: context.rs(88),
                        height: context.rs(58),
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                        errorBuilder: (_, _, _) => ColoredBox(
                          color: _fIce,
                          child: SizedBox(
                            width: context.rs(88),
                            height: context.rs(58),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: context.rs(4)),
                    Text(
                      'Your Support Feeds Hope',
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: context.font(11),
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                        color: _fNavy,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: context.rs(12)),
          _impactStrip(),
          SizedBox(height: context.rs(12)),
          Row(
            children: [
              for (final r in _presets) ...[
                Expanded(
                  child: _amountChip(
                    key: ValueKey('foundation_amount_$r'),
                    label: '₹$r',
                    selected: donated == r,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      pay.setDonationPaise(donated == r ? 0 : r * 100);
                      setState(() {});
                    },
                    animDuration: d,
                  ),
                ),
                SizedBox(width: context.rs(4)),
              ],
              Expanded(
                flex: 2,
                child: _amountChip(
                  key: const ValueKey('foundation_custom'),
                  label: custom ? '₹$donated' : 'Custom',
                  selected: custom,
                  onTap: _openCustom,
                  animDuration: d,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _impactStrip() {
    final stats = [
      (Icons.soup_kitchen, widget.mealsServed, 'Meals Served', _fRust),
      (
        Icons.sentiment_satisfied,
        widget.childrenSupported,
        'Supported',
        _fAmber,
      ),
      (
        Icons.volunteer_activism,
        widget.donationPercent,
        'Direct Help',
        _fGreen,
      ),
    ];
    return Container(
      key: const ValueKey('foundation_impact_strip'),
      padding: EdgeInsets.all(context.rs(8)),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _fBorder.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            Expanded(child: _statCell(stats[i])),
            if (i != stats.length - 1)
              Container(
                width: 1,
                height: context.rs(34),
                color: _fBorder.withValues(alpha: 0.7),
              ),
          ],
        ],
      ),
    );
  }

  Widget _statCell((IconData, String, String, Color) stat) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: context.rs(28),
          height: context.rs(28),
          decoration: BoxDecoration(color: stat.$4, shape: BoxShape.circle),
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
                  fontSize: context.font(12),
                  fontWeight: FontWeight.w600,
                  height: 1.0,
                  color: _fNavy,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                stat.$3,
                maxLines: 2,
                style: TextStyle(
                  fontSize: context.font(10),
                  height: 1.15,
                  fontWeight: FontWeight.w400,
                  color: _fMuted,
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
    required VoidCallback onTap,
    required Duration animDuration,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: animDuration,
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? _fNavy : Colors.white,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: selected ? _fNavy : _fBorder.withValues(alpha: 0.65),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: label.length > 5 ? 11 : 12,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : _fNavy,
            ),
          ),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: _fIce,
      title: const Text(
        'Support OXRO Foundation',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: _fNavy,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your contribution supports meals for children.',
            style: TextStyle(fontSize: 12, color: _fMuted),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('foundation_custom_field'),
            controller: _controller,
            autofocus: true,
            cursorColor: _fNavy,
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
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _fBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _fNavy, width: 1.6),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel', style: TextStyle(color: _fMuted)),
        ),
        FilledButton(
          key: const ValueKey('foundation_custom_apply'),
          onPressed: _apply,
          style: FilledButton.styleFrom(
            backgroundColor: _fNavy,
            foregroundColor: Colors.white,
          ),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
