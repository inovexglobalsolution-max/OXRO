import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:oxro_pricing/oxro_pricing.dart';

import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/payment_brand_icons.dart';
import 'package:oxro/features/checkout/data/card_network.dart';
import 'package:oxro/features/checkout/data/card_token_service.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';
import 'package:oxro/features/checkout/data/razorpay_card_service.dart';
import 'package:oxro/features/checkout/data/saved_card.dart';
import 'package:oxro/features/checkout/presentation/widgets/cod_smart_change_dialog.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/wallet/data/wallet_store.dart';

const _stitchBg = Color(0xFFF7F9FC);
const _stitchAccent = Color(0xFF002E69);
const _stitchOrange = Color(0xFF002E69);
const _stitchInk = Color(0xFF0F172A);
const _stitchMuted = Color(0xFF64748B);
const _stitchLine = Color(0xFFE2E8F0);
const _stitchPink = Color(0xFFFFF9F6);
const _stitchGreen = Color(0xFF059669);

/// Premium Payment Methods screen - dedicated selection page inspired by
/// modern food-delivery flows. Keeps selection state in PaymentStore so
/// checkout updates instantly when navigating back.
class PaymentMethodScreen extends StatefulWidget {
  const PaymentMethodScreen({super.key});

  @override
  State<PaymentMethodScreen> createState() => _PaymentMethodScreenState();
}

class _PaymentMethodScreenState extends State<PaymentMethodScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..forward();
    _loadSavedCards();
  }

  Future<void> _loadSavedCards() async {
    final cards = await RazorpayCardService.instance.syncCards();
    if (!mounted) return;
    PaymentStore.instance.setSavedCards(cards);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _pick(PaymentMethod m, String label, {String? upiApp, SavedCard? card}) {
    HapticFeedback.selectionClick();
    PaymentStore.instance.select(m, label: label, upiApp: upiApp, card: card);
    setState(() {});
    _anim.forward(from: 0.0);
  }

  Future<void> _startCardSaveFlow() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save card securely'),
        content: const Text(
          'You will enter card details inside Razorpay secure checkout. '
          'OXRO will not store your card number or CVV. '
          'If required by your bank/Razorpay, complete OTP/authentication. '
          'Continue to save this card for future payments?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final cards = await RazorpayCardService.instance.addCardViaRazorpay(
        context: context,
      );
      if (!mounted) return;
      Navigator.of(context).pop(); // loader
      PaymentStore.instance.setSavedCards(cards);
      if (cards.isNotEmpty) {
        final latest = cards.first;
        PaymentStore.instance.select(
          PaymentMethod.card,
          label: latest.displayLabel,
          card: latest,
        );
      }
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Card saved securely. Select it and confirm order.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop(); // loader
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  String _recommendedIcon(PaymentMethod m) => switch (m) {
    PaymentMethod.card => 'assets/images/payment_methods/visa.svg',
    PaymentMethod.wallet => 'assets/images/payment_methods/oxo_money.png',
    PaymentMethod.cod => 'assets/images/payment_methods/cod.png',
    PaymentMethod.upi => 'assets/images/payment_methods/upi_official.svg',
  };

  /// COD gate: mandatory OXRO Smart Change consent before selection.
  /// Declining (or dismissing) keeps the customer on payment selection
  /// - COD is never selected without a server-confirmed activation.
  Future<void> _selectCod(BuildContext context, PaymentStore pay) async {
    HapticFeedback.selectionClick();
    // Consent already valid for the current quote -> no duplicate popup.
    if (pay.hasCodSmartChange && pay.codConsentAmountPaise == pay.toPayPaise) {
      _pick(PaymentMethod.cod, 'Cash on Delivery');
      return;
    }
    final result = await showDialog<CodSmartChangeResult>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => CodSmartChangeDialog(orderAmountPaise: pay.toPayPaise),
    );
    if (!mounted) return;
    if (result == null || !result.confirmed || result.txnId == null) return;
    pay.setCodSmartChange(
      txnId: result.txnId!,
      cashAmount: (result.cashAmountPaise ?? 0) / 100.0,
      walletCreditPaise: result.walletCreditPaise ?? 0,
      consentAmountPaise: pay.toPayPaise,
    );
    _pick(PaymentMethod.cod, 'Cash on Delivery');
  }

  @override
  Widget build(BuildContext context) {
    final pay = PaymentStore.instance;
    final selectedMethod = pay.method;
    final selectedLabel = pay.paymentLabel;
    final compact = context.isSmallPhone;
    return Scaffold(
      backgroundColor: _stitchBg,
      appBar: AppBar(
        backgroundColor: _stitchBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 72,
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: _stitchLine),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF102A43).withValues(alpha: 0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: _stitchInk,
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Select Payment Method',
              key: ValueKey('payment_method_title'),
              maxLines: 2,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                height: 1.2,
                color: _stitchInk,
              ),
            ),
            Text(
              'Order ID: ${OrderStore.instance.all.isEmpty ? '-' : '#${OrderStore.instance.all.first.id}'}',
              key: const ValueKey('payment_method_order_id'),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF334155),
              ),
            ),
          ],
        ),
        actions: compact
            ? const []
            : [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_user_rounded,
                          size: 14,
                          color: _stitchGreen,
                        ),
                        SizedBox(width: 4),
                        Text(
                          '100% SECURE',
                          style: TextStyle(
                            color: Color(0xFF047857),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
        centerTitle: false,
      ),
      body: FadeTransition(
        opacity: _anim,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 10),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(_anim),
          child: ListenableBuilder(
            listenable: PaymentStore.instance,
            builder: (context, _) {
              final payStore = PaymentStore.instance;
              return ListView(
                padding: EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: context.padX,
                ),
                children: [
                  _AmountCard(amount: payStore.toPayPaise),
                  // Recommended - top UPI apps + previously selected method.
                  const _SectionTitle(
                    'RECOMMENDED',
                    showDot: true,
                    trailing: 'FASTEST CHECKOUT',
                  ),
                  if (selectedLabel != 'UPI' &&
                      selectedLabel != 'Google Pay' &&
                      selectedLabel != 'PhonePe')
                    _PremiumRow(
                      iconAsset: _recommendedIcon(selectedMethod),
                      label: selectedLabel,
                      subtitle: 'Previously selected',
                      badge: 'RECENT',
                      selected: true,
                      onTap: () {},
                    ),
                  _PremiumRow(
                    iconAsset:
                        'assets/images/payment_methods/google_pay_official.svg',
                    label: 'Google Pay (GPay)',
                    subtitle: 'Recommended UPI app',
                    badge: 'RECOMMENDED',
                    selected: selectedLabel == 'Google Pay',
                    onTap: () =>
                        _pick(PaymentMethod.upi, 'Google Pay', upiApp: 'gpay'),
                  ),
                  _PremiumRow(
                    iconAsset:
                        'assets/images/payment_methods/phonepe_official.svg',
                    label: 'PhonePe',
                    subtitle: 'Recommended UPI app',
                    badge: 'RECOMMENDED',
                    selected: selectedLabel == 'PhonePe',
                    onTap: () =>
                        _pick(PaymentMethod.upi, 'PhonePe', upiApp: 'phonepe'),
                  ),

                  // UPI Payments
                  const _SectionTitle('UPI PAYMENTS'),
                  _PremiumRow(
                    iconAsset:
                        'assets/images/payment_methods/google_pay_official.svg',
                    label: 'Google Pay (GPay)',
                    subtitle: 'Fast, secure UPI payments',
                    selected: selectedLabel == 'Google Pay',
                    onTap: () =>
                        _pick(PaymentMethod.upi, 'Google Pay', upiApp: 'gpay'),
                  ),
                  _PremiumRow(
                    iconAsset:
                        'assets/images/payment_methods/phonepe_official.svg',
                    label: 'PhonePe',
                    subtitle: 'Fast, secure UPI payments',
                    selected: selectedLabel == 'PhonePe',
                    onTap: () =>
                        _pick(PaymentMethod.upi, 'PhonePe', upiApp: 'phonepe'),
                  ),
                  _PremiumRow(
                    iconAsset:
                        'assets/images/payment_methods/whatsapp_official.svg',
                    label: 'WhatsApp Pay',
                    subtitle: 'Fast, secure UPI payments',
                    selected: selectedLabel == 'WhatsApp Pay',
                    onTap: () => _pick(
                      PaymentMethod.upi,
                      'WhatsApp Pay',
                      upiApp: 'whatsapp',
                    ),
                  ),
                  _PremiumRow(
                    iconAsset:
                        'assets/images/payment_methods/paytm_official.png',
                    label: 'Paytm',
                    subtitle: 'Fast, secure UPI payments',
                    selected: selectedLabel == 'Paytm',
                    onTap: () =>
                        _pick(PaymentMethod.upi, 'Paytm', upiApp: 'paytm'),
                  ),
                  _PremiumRow(
                    iconAsset: 'assets/images/payment_methods/upi_official.svg',
                    label: 'Other UPI Apps',
                    subtitle: 'Pay with any UPI app',
                    selected: selectedLabel == 'UPI',
                    onTap: () => _pick(PaymentMethod.upi, 'UPI', upiApp: 'any'),
                  ),
                  // UPI ID entry
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 4),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      elevation: 0,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _openUpiVerification(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFFEFF4FF,
                                  ).withValues(alpha: 0.6),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.account_circle_rounded,
                                  size: 22,
                                  color: Color(0xFF1769FF),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Enter UPI ID',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF102A43),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Verify with your UPI app',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF62758A),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: Color(0xFF62758A),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Credit & Debit Cards
                  const SizedBox(height: 8),
                  const _SectionTitle('CARDS'),
                  _PremiumRow(
                    iconAsset: 'assets/images/payment_methods/visa.svg',
                    label: 'Add Credit Card',
                    selected: selectedLabel == 'Credit Card',
                    onTap: _startCardSaveFlow,
                  ),
                  _PremiumRow(
                    iconAsset: 'assets/images/payment_methods/mastercard.svg',
                    label: 'Add Debit Card',
                    selected: selectedLabel == 'Debit Card',
                    onTap: _startCardSaveFlow,
                  ),
                  if (payStore.savedCards.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    const _SectionTitle('SAVED CARDS'),
                    for (final card in payStore.savedCards)
                      _SavedCardRow(
                        card: card,
                        selected:
                            selectedMethod == PaymentMethod.card &&
                            payStore.selectedCard?.id == card.id,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          PaymentStore.instance.select(
                            PaymentMethod.card,
                            label: card.displayLabel,
                            card: card,
                          );
                          setState(() {});
                        },
                      ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE5EBF2)),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 16,
                              color: Color(0xFF1769FF),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Saved cards are tokenized securely '
                                'via the payment gateway.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF62758A),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Wallets
                  const SizedBox(height: 8),
                  const _SectionTitle('WALLETS'),
                  _PremiumRow(
                    iconAsset: 'assets/images/payment_methods/oxo_money.png',
                    label: 'OXO Money',
                    selected: selectedMethod == PaymentMethod.wallet,
                    subtitle:
                        'Balance ${Money.inr(WalletStore.instance.balancePaise)}',
                    onTap: () {
                      final balance = WalletStore.instance.balancePaise;
                      if (balance < payStore.toPayPaise) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Insufficient wallet balance - top up',
                            ),
                          ),
                        );
                        return;
                      }
                      _pick(PaymentMethod.wallet, 'OXO Money');
                    },
                  ),
                  _PremiumRow(
                    iconAsset: 'assets/images/payment_methods/wallet.png',
                    label: 'Other Wallets',
                    selected: selectedLabel == 'Other Wallet',
                    subtitle: 'Pay via supported wallet apps',
                    onTap: () => _pick(PaymentMethod.wallet, 'Other Wallet'),
                  ),

                  // Other Payment Options
                  const SizedBox(height: 8),
                  const _SectionTitle('OTHER PAYMENT OPTIONS'),
                  _PremiumRow(
                    iconAsset: 'assets/images/payment_methods/bank_all.png',
                    label: 'Select Bank',
                    selected:
                        selectedMethod == PaymentMethod.upi &&
                        selectedLabel == 'Net Banking',
                    subtitle: 'Popular banks · View all',
                    onTap: () => _showNetBanking(context),
                  ),

                  _PremiumRow(
                    iconAsset: 'assets/images/payment_methods/cod.png',
                    label: 'Cash on Delivery',
                    selected: selectedMethod == PaymentMethod.cod,
                    subtitle: 'Pay with cash at delivery',
                    onTap: () => _selectCod(context, payStore),
                  ),

                  const SizedBox(height: 80),
                ],
              );
            },
          ),
        ),
      ),
      bottomNavigationBar: _StickyConfirm(context: context),
    );
  }

  void _openUpiVerification(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final controller = TextEditingController();
        String? error;
        return StatefulBuilder(
          builder: (ctx, setState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                20 + MediaQuery.of(ctx).padding.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Enter UPI ID',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF102A43),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Enter your UPI address (e.g., yourname@upi)',
                    style: TextStyle(fontSize: 12, color: Color(0xFF62758A)),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    cursorColor: const Color(0xFFFF6A00),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      hintText: 'yourname@upi',
                      errorText: error,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      prefixIcon: const Icon(
                        Icons.account_circle_rounded,
                        color: Color(0xFF1769FF),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE5EBF2)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: Color(0xFFFF6A00),
                          width: 1.5,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 16,
                      ),
                    ),
                    onSubmitted: (_) => _applyUpi(ctx, controller, setState),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => _applyUpi(ctx, controller, setState),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6A00),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text(
                        'Verify & Continue',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _applyUpi(
    BuildContext ctx,
    TextEditingController c,
    StateSetter setBottomState,
  ) {
    final value = c.text.trim();
    if (value.isEmpty || !value.contains('@')) {
      setBottomState(() => '');
      return;
    }
    Navigator.of(ctx).pop();
    _pick(PaymentMethod.upi, value.isNotEmpty ? value : 'UPI');
  }

  void _showNetBanking(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final banks = [
          {
            'name': 'State Bank of India',
            'icon': Icons.account_balance_rounded,
          },
          {'name': 'HDFC Bank', 'icon': Icons.account_balance_rounded},
          {'name': 'ICICI Bank', 'icon': Icons.account_balance_rounded},
          {'name': 'Axis Bank', 'icon': Icons.account_balance_rounded},
          {
            'name': 'Punjab National Bank',
            'icon': Icons.account_balance_rounded,
          },
          {
            'name': 'Kotak Mahindra Bank',
            'icon': Icons.account_balance_rounded,
          },
          {'name': 'Canara Bank', 'icon': Icons.account_balance_rounded},
        ];
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.of(ctx).padding.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Select Bank',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF102A43),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Continue to your bank\'s secure page',
                  style: TextStyle(fontSize: 12, color: Color(0xFF62758A)),
                ),
                const SizedBox(height: 16),
                ...banks.map(
                  (b) => ListTile(
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F7FB),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        b['icon'] as IconData,
                        size: 20,
                        color: const Color(0xFF1769FF),
                      ),
                    ),
                    title: Text(
                      b['name'] as String,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF102A43),
                      ),
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _pick(PaymentMethod.upi, 'Net Banking');
                    },
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.showDot = false, this.trailing});

  final String title;
  final bool showDot;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
      child: Row(
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                letterSpacing: 0.6,
                color: _stitchMuted,
              ),
            ),
          ),
          if (showDot) ...[
            const SizedBox(width: 6),
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: _stitchOrange,
                shape: BoxShape.circle,
              ),
            ),
          ],
          if (trailing != null) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.bolt_rounded,
                    size: 14,
                    color: _stitchOrange,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      trailing!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: _stitchOrange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AmountCard extends StatelessWidget {
  const _AmountCard({required this.amount});

  final int amount;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Colors.white, Color(0xFFFFFBEB)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFFEF3C7)),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.06),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'TOTAL PAYABLE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: _stitchMuted,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                Money.inr(amount),
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: _stitchInk,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            children: [
              Text(
                'View Details',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
              SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, size: 16, color: _stitchMuted),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PremiumRow extends StatelessWidget {
  const _PremiumRow({
    required this.iconAsset,
    required this.label,
    required this.selected,
    this.subtitle,
    this.badge,
    required this.onTap,
  });
  final String iconAsset;
  final String label;
  final bool selected;
  final String? subtitle;

  /// Small pill rendered top-right of the row (e.g. RECOMMENDED).
  final String? badge;
  final VoidCallback onTap;

  static const _accent = _stitchAccent;
  static const _ink = _stitchInk;
  static const _muted = _stitchMuted;
  static const _line = _stitchLine;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Colors.white, _stitchPink],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: selected ? null : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? _accent : _line,
            width: selected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? _accent.withValues(alpha: 0.18)
                  : const Color(0xFF102A43).withValues(alpha: 0.03),
              blurRadius: selected ? 18 : 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            splashColor: _accent.withValues(alpha: 0.08),
            highlightColor: _accent.withValues(alpha: 0.04),
            onTap: onTap,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                  child: Row(
                    children: [
                      // Stitch brand tile (multi-colour logo builders).
                      PaymentBrandIcon.forAsset(iconAsset),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: _ink,
                                letterSpacing: -0.2,
                              ),
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: _muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutBack,
                        child: selected
                            ? const _SelectedCheck(key: ValueKey('check'))
                            : Container(
                                key: const ValueKey('empty'),
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: _line, width: 1.5),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                if (badge != null)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [_stitchOrange, Color(0xFFF59E0B)],
                        ),
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(10),
                          topRight: Radius.circular(20),
                        ),
                      ),
                      child: Text(
                        badge!,
                        style: const TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                          color: Colors.white,
                        ),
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

class _SelectedCheck extends StatelessWidget {
  const _SelectedCheck({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: const BoxDecoration(
        color: _stitchAccent,
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
    );
  }
}

class _SavedCardRow extends StatelessWidget {
  static const _stitchAccent = Color(0xFFF36B2C);
  static const _stitchInk = Color(0xFF1A1A1A);
  static const _stitchMuted = Color(0xFF7A7A7A);
  final SavedCard card;
  final bool selected;
  final VoidCallback onTap;

  const _SavedCardRow({
    required this.card,
    required this.selected,
    required this.onTap,
  });

  Future<void> _setDefault(BuildContext context) async {
    try {
      final updated = await CardTokenService.instance.setDefault(card.id);
      PaymentStore.instance.setDefaultSavedCard(updated.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not set default card')),
        );
      }
    }
  }

  Future<void> _delete(BuildContext context) async {
    try {
      await CardTokenService.instance.deleteCard(card.id);
      PaymentStore.instance.removeSavedCard(card.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Could not delete card')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: ValueKey('saved_card_${card.id}'),
      button: true,
      selected: selected,
      label: card.displayLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFFFFEFE5)
                      : const Color(0xFFF8F6F3),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? const Color(0x73F36B2C)
                        : const Color(0xFFEEE9E3),
                  ),
                ),
                child: Center(
                  child: SizedBox(
                    width: 28,
                    child: card.network.asset.isEmpty
                        ? Icon(
                            Icons.credit_card_rounded,
                            color: selected ? _stitchAccent : _stitchMuted,
                          )
                        : (card.network.asset.endsWith('.svg')
                              ? SvgPicture.asset(card.network.asset, width: 28)
                              : Image.asset(
                                  card.network.asset,
                                  width: 28,
                                  fit: BoxFit.contain,
                                )),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${card.network.label} ${card.cardType}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: _stitchInk,
                            ),
                          ),
                        ),
                        if (card.isDefault)
                          Container(
                            key: ValueKey('saved_card_default_${card.id}'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF7EE),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Default',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF2E7D32),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      card.maskedNumber,
                      key: ValueKey('saved_card_last4_${card.id}'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _stitchMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (card.cardHolderName.isNotEmpty) card.cardHolderName,
                        'Exp ${card.expiryLabel}',
                      ].join(' ? '),
                      key: ValueKey('saved_card_meta_${card.id}'),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: _stitchMuted,
                      ),
                    ),
                    Row(
                      children: [
                        if (!card.isDefault)
                          TextButton(
                            key: ValueKey('saved_card_set_default_${card.id}'),
                            onPressed: () => _setDefault(context),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('Set default'),
                          ),
                        if (!card.isDefault) const SizedBox(width: 10),
                        TextButton(
                          key: ValueKey('saved_card_delete_${card.id}'),
                          onPressed: () => _delete(context),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFC0392B),
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? _stitchAccent : Colors.white,
                  border: Border.all(
                    color: selected ? _stitchAccent : const Color(0xFFD8D2CB),
                    width: 1.6,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CardEntryScreen extends StatefulWidget {
  const CardEntryScreen({super.key, required this.cardType});
  final String cardType;

  @override
  State<CardEntryScreen> createState() => _CardEntryScreenState();
}

class _CardEntryScreenState extends State<CardEntryScreen> {
  final _number = TextEditingController();
  final _name = TextEditingController();
  final _expiry = TextEditingController();
  final _cvv = TextEditingController();
  final _numberFocus = FocusNode();
  final _nameFocus = FocusNode();
  final _expiryFocus = FocusNode();
  final _cvvFocus = FocusNode();

  bool _submitted = false;
  bool _saving = false;
  String? _saveError;
  final Set<String> _touched = <String>{};

  @override
  void initState() {
    super.initState();
    for (final c in [_number, _name, _expiry, _cvv]) {
      c.addListener(_onChanged);
    }
    _numberFocus.addListener(() => _markTouched('number', _numberFocus));
    _nameFocus.addListener(() => _markTouched('name', _nameFocus));
    _expiryFocus.addListener(() => _markTouched('expiry', _expiryFocus));
    _cvvFocus.addListener(() => _markTouched('cvv', _cvvFocus));
  }

  void _markTouched(String key, FocusNode node) {
    if (!node.hasFocus) {
      setState(() => _touched.add(key));
    }
  }

  void _onChanged() {
    if (mounted) setState(() => _saveError = null);
  }

  @override
  void dispose() {
    for (final c in [_number, _name, _expiry, _cvv]) {
      c.removeListener(_onChanged);
      c.dispose();
    }
    for (final f in [_numberFocus, _nameFocus, _expiryFocus, _cvvFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  String get _digits => CardNetworkDetector.digitsOnly(_number.text);
  CardNetwork get _network => CardNetworkDetector.detect(_digits);

  String? _numberError() {
    final d = _digits;
    if (d.isEmpty) return 'Card number is required';
    if (d.length < 13) return 'Enter a valid card number';
    if (!CardNetworkDetector.isValidLength(_network, d)) {
      return 'Enter a valid card number';
    }
    if (!CardNetworkDetector.luhnValid(d)) return 'Card number is invalid';
    return null;
  }

  String? _nameError() {
    if (_name.text.trim().isEmpty) return 'Cardholder name is required';
    return null;
  }

  String? _expiryError() {
    final v = _expiry.text.trim();
    if (v.isEmpty) return 'Expiry is required';
    final p = CardNetworkDetector.parseExpiry(v);
    if (p == null) return 'Enter a valid MM/YY';
    if (CardNetworkDetector.isExpired(v, DateTime.now())) {
      return 'Card has expired';
    }
    return null;
  }

  String? _cvvError() {
    final v = CardNetworkDetector.digitsOnly(_cvv.text);
    if (v.isEmpty) return 'CVV is required';
    if (!CardNetworkDetector.cvvValid(v, _network)) return 'Enter a valid CVV';
    return null;
  }

  bool get _valid =>
      _numberError() == null &&
      _nameError() == null &&
      _expiryError() == null &&
      _cvvError() == null;

  bool _showError(String key, String? error) {
    if (error == null) return false;
    if (_submitted) return true;
    if (_touched.contains(key)) return true;
    final text = switch (key) {
      'number' => _number.text,
      'name' => _name.text,
      'expiry' => _expiry.text,
      'cvv' => _cvv.text,
      _ => '',
    };
    return text.isNotEmpty;
  }

  Future<void> _save() async {
    setState(() {
      _submitted = true;
      _saveError = null;
    });
    if (!_valid || _saving) return;
    setState(() => _saving = true);
    try {
      final d = _digits;
      final p = CardNetworkDetector.parseExpiry(_expiry.text)!;
      final card = await CardTokenService.instance.tokenize(
        number: d,
        expiryMonth: p.$1.toString().padLeft(2, '0'),
        expiryYear: p.$2.toString(),
        cvv: CardNetworkDetector.digitsOnly(_cvv.text),
        holderName: _name.text.trim(),
        cardType: widget.cardType,
      );
      if (!mounted) return;
      Navigator.of(context).pop(card);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final numberError = _numberError();
    final nameError = _nameError();
    final expiryError = _expiryError();
    final cvvError = _cvvError();
    final network = _network;
    final showNetwork = network != CardNetwork.unknown;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text('${widget.cardType} Details'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF102A43)),
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter card details securely. Your information is encrypted and never stored locally.',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF62758A),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 20),
            _field(
              'Card Number',
              _number,
              fieldKey: const ValueKey('card_number_field'),
              focusNode: _numberFocus,
              keyboard: TextInputType.number,
              hint: '1234 5678 9012 3456',
              errorText: _showError('number', numberError) ? numberError : null,
              suffix: showNetwork
                  ? _InlineNetworkBadge(
                      key: const ValueKey('card_network_badge'),
                      network: network,
                    )
                  : null,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                _CardNumberFormatter(),
                LengthLimitingTextInputFormatter(19),
              ],
            ),
            _field(
              'Cardholder Name',
              _name,
              fieldKey: const ValueKey('card_name_field'),
              focusNode: _nameFocus,
              hint: 'Your name as on card',
              errorText: _showError('name', nameError) ? nameError : null,
              textCapitalization: TextCapitalization.words,
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _field(
                    'Expiry (MM/YY)',
                    _expiry,
                    fieldKey: const ValueKey('card_expiry_field'),
                    focusNode: _expiryFocus,
                    keyboard: TextInputType.number,
                    hint: 'MM/YY',
                    errorText: _showError('expiry', expiryError)
                        ? expiryError
                        : null,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9/]')),
                      LengthLimitingTextInputFormatter(5),
                      _ExpiryFormatter(),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _field(
                    'CVV',
                    _cvv,
                    fieldKey: const ValueKey('card_cvv_field'),
                    focusNode: _cvvFocus,
                    keyboard: TextInputType.number,
                    hint: '123',
                    obscure: true,
                    errorText: _showError('cvv', cvvError) ? cvvError : null,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                  ),
                ),
              ],
            ),
            if (_saveError != null) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _saveError!,
                  key: const ValueKey('card_save_error'),
                  style: const TextStyle(
                    color: Color(0xFFDC2626),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            FilledButton(
              key: const ValueKey('card_save_button'),
              onPressed: (_valid && !_saving) ? _save : null,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFF6A00),
                disabledBackgroundColor: const Color(0xFFFFB380),
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Text(
                      'Save & Continue',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController c, {
    required Key fieldKey,
    FocusNode? focusNode,
    bool obscure = false,
    String? hint,
    String? errorText,
    Widget? suffix,
    TextInputType? keyboard = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: Color(0xFF102A43),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: fieldKey,
          controller: c,
          focusNode: focusNode,
          obscureText: obscure,
          keyboardType: keyboard,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: hint,
            errorText: errorText,
            suffixIcon: suffix == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: suffix,
                  ),
            suffixIconConstraints: const BoxConstraints(
              minHeight: 24,
              minWidth: 24,
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 16,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE5EBF2)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: errorText != null
                    ? const Color(0xFFDC2626)
                    : const Color(0xFFE5EBF2),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: errorText != null
                    ? const Color(0xFFDC2626)
                    : const Color(0xFFFF6A00),
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFDC2626)),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Color(0xFFDC2626),
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _InlineNetworkBadge extends StatelessWidget {
  const _InlineNetworkBadge({super.key, required this.network});
  final CardNetwork network;

  @override
  Widget build(BuildContext context) {
    final asset = network.asset;
    if (asset.isNotEmpty) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(asset, width: 34, height: 22, fit: BoxFit.contain),
          const SizedBox(width: 6),
          Text(
            network.label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Color(0xFF102A43),
            ),
          ),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        network.label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w900,
          color: Color(0xFF0F4C81),
        ),
      ),
    );
  }
}

class _CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final capped = digits.length > 16 ? digits.substring(0, 16) : digits;
    final buf = StringBuffer();
    for (var i = 0; i < capped.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(capped[i]);
    }
    final result = buf.toString();

    // Map cursor by counting digits before cursor in newValue.
    final selectionIndex = newValue.selection.end.clamp(
      0,
      newValue.text.length,
    );
    var digitsBeforeCursor = 0;
    for (var i = 0; i < selectionIndex; i++) {
      if (RegExp(r'\d').hasMatch(newValue.text[i])) digitsBeforeCursor++;
    }
    digitsBeforeCursor = digitsBeforeCursor.clamp(0, capped.length);

    var offset = 0;
    var seenDigits = 0;
    while (offset < result.length && seenDigits < digitsBeforeCursor) {
      if (RegExp(r'\d').hasMatch(result[offset])) seenDigits++;
      offset++;
    }
    return TextEditingValue(
      text: result,
      selection: TextSelection.collapsed(
        offset: offset.clamp(0, result.length),
      ),
    );
  }
}

class _ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final capped = digits.length > 4 ? digits.substring(0, 4) : digits;
    String result;
    if (capped.length <= 2) {
      result = capped;
    } else {
      result = '${capped.substring(0, 2)}/${capped.substring(2)}';
    }

    final selectionIndex = newValue.selection.end.clamp(
      0,
      newValue.text.length,
    );
    var digitsBeforeCursor = 0;
    for (var i = 0; i < selectionIndex; i++) {
      if (RegExp(r'\d').hasMatch(newValue.text[i])) digitsBeforeCursor++;
    }
    digitsBeforeCursor = digitsBeforeCursor.clamp(0, capped.length);
    var offset = 0;
    var seenDigits = 0;
    while (offset < result.length && seenDigits < digitsBeforeCursor) {
      if (RegExp(r'\d').hasMatch(result[offset])) seenDigits++;
      offset++;
    }
    return TextEditingValue(
      text: result,
      selection: TextSelection.collapsed(
        offset: offset.clamp(0, result.length),
      ),
    );
  }
}

class _StickyConfirm extends StatefulWidget {
  const _StickyConfirm({required this.context});

  final BuildContext context;

  @override
  State<_StickyConfirm> createState() => _StickyConfirmState();
}

class _StickyConfirmState extends State<_StickyConfirm> {
  bool _pressed = false;

  String _categoryFor(String label) => switch (label) {
    'Google Pay' || 'PhonePe' || 'WhatsApp Pay' || 'Paytm' || 'UPI' => 'UPI',

    'Credit Card' || 'Debit Card' => 'CARD',

    'Net Banking' => 'BANK',

    'Cash on Delivery' => 'COD',

    'OXO Money' || 'Other Wallet' => 'WALLET',

    _ => label.contains('????') ? 'CARD' : 'PAYMENT',
  };

  @override
  Widget build(BuildContext context) {
    final selectedLabel = PaymentStore.instance.paymentLabel.trim();

    final canConfirm = selectedLabel.isNotEmpty;

    return SafeArea(
      top: false,

      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),

        decoration: BoxDecoration(
          color: Colors.white,

          border: const Border(top: BorderSide(color: Color(0xFFE8EDF3))),

          boxShadow: [
            BoxShadow(
              color: const Color(0xFF102A43).withValues(alpha: 0.06),

              blurRadius: 14,

              offset: const Offset(0, -4),
            ),
          ],
        ),

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,

          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                mainAxisSize: MainAxisSize.min,

                children: [
                  const Text(
                    'SELECTED METHOD',

                    style: TextStyle(
                      fontSize: 10,

                      fontWeight: FontWeight.w800,

                      letterSpacing: 0.8,

                      color: _stitchMuted,
                    ),
                  ),

                  const SizedBox(height: 2),

                  Text(
                    _categoryFor(selectedLabel),

                    style: const TextStyle(
                      fontSize: 15,

                      fontWeight: FontWeight.w800,

                      color: _stitchInk,
                    ),
                  ),

                  Text(
                    canConfirm ? selectedLabel : 'Choose a payment method',

                    key: const ValueKey('payment_selected_label'),

                    maxLines: 1,

                    overflow: TextOverflow.ellipsis,

                    style: const TextStyle(
                      fontSize: 12,

                      fontWeight: FontWeight.w700,

                      color: _stitchAccent,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              flex: 2,

              child: Listener(
                onPointerDown: (_) => setState(() => _pressed = true),

                onPointerUp: (_) => setState(() => _pressed = false),

                onPointerCancel: (_) => setState(() => _pressed = false),

                child: AnimatedScale(
                  scale: _pressed ? 0.97 : 1.0,

                  duration: const Duration(milliseconds: 120),

                  child: Material(
                    color: Colors.transparent,

                    child: InkWell(
                      onTap: canConfirm
                          ? () => Navigator.of(context).pop()
                          : null,

                      borderRadius: BorderRadius.circular(16),

                      child: Container(
                        width: double.infinity,

                        padding: const EdgeInsets.symmetric(vertical: 15),

                        decoration: BoxDecoration(
                          gradient: canConfirm
                              ? const LinearGradient(
                                  colors: [_stitchOrange, Color(0xFF0051AF)],
                                )
                              : const LinearGradient(
                                  colors: [
                                    Color(0xFFC7D2FE),

                                    Color(0xFFBFDBFE),
                                  ],
                                ),

                          borderRadius: BorderRadius.circular(16),

                          boxShadow: canConfirm
                              ? [
                                  BoxShadow(
                                    color: _stitchOrange.withValues(
                                      alpha: 0.35,
                                    ),

                                    blurRadius: 14,

                                    offset: const Offset(0, 6),
                                  ),
                                ]
                              : null,
                        ),

                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,

                          children: [
                            Text(
                              'Confirm',

                              style: TextStyle(
                                color: Colors.white,

                                fontWeight: FontWeight.w800,

                                fontSize: 15,

                                letterSpacing: 0.2,
                              ),
                            ),

                            SizedBox(width: 6),

                            Icon(
                              Icons.arrow_forward_rounded,

                              color: Colors.white,

                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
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
