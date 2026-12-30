import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

import 'package:oxro_pricing/oxro_pricing.dart';

import 'package:oxro/app/api/customer_identity.dart';

import 'package:oxro/app/widgets/oxro_pull_to_refresh.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';

import 'package:oxro/app/widgets/payment_route_sheet.dart';

import 'package:oxro/features/account/data/profile_store.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';

import 'package:oxro/features/home/data/home_data.dart';

import 'package:oxro/features/wallet/data/smart_change_credit.dart';

import 'package:oxro/features/wallet/data/wallet_store.dart';

import 'package:oxro/features/wallet/data/wallet_topup.dart';

/// OXRO Money - balance + top-up + ledger.

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen>
    with TickerProviderStateMixin {
  static const Color _primary = Color(0xFF003EC7);

  static const Color _primaryBright = Color(0xFF0052FF);

  static const Color _background = Color(0xFFFBF8FF);

  static const Color _surface = Color(0xFFFFFFFF);

  static const Color _surfaceLow = Color(0xFFF3F2FF);

  static const Color _outline = Color(0xFFC3C5D9);

  static const Color _muted = Color(0xFF434656);

  static const Color _success = Color(0xFF0D7A4A);

  final _amtCtrl = TextEditingController();

  int? _selectedPreset;

  bool _processing = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyCreditedSmartChange();
    });
  }

  /// Applies server-credited Smart Change transactions not yet in the

  /// local ledger (idempotent via txn id) + posts the notification.

  Future<void> _applyCreditedSmartChange() async {
    try {
      await SmartChangeWalletCredit.apply();
    } catch (_) {
      // Best-effort - never block the wallet screen when offline.
    }
  }

  @override
  void dispose() {
    _amtCtrl.dispose();

    super.dispose();
  }

  void _selectPreset(int amount) {
    setState(() {
      _selectedPreset = amount;

      _amtCtrl.text = amount.toString();
    });
  }

  void _add(int amount) {
    if (_processing) return;

    FocusScope.of(context).unfocus();

    _selectPreset(amount);

    _pay(amount);
  }

  void _addCustom() {
    if (_processing) return;

    FocusScope.of(context).unfocus();

    final v = int.tryParse(_amtCtrl.text.trim());

    if (v == null || v <= 0) {
      showOxroSnack(context, 'Enter a valid amount');

      return;
    }

    _pay(v);
  }

  /// Razorpay top-up: validate -> create order -> open checkout -> verify
  /// server-side -> refresh balance + history. The wallet is never credited
  /// before the backend has verified the payment.
  Future<void> _pay(int amount) async {
    if (_processing) return;
    final validationError = WalletTopUp.validationError(amount);
    if (validationError != null) {
      showOxroSnack(context, validationError);
      return;
    }
    PaymentMethod method = PaymentMethod.upi;
    String? upiApp;
    // Widget tests drive the flow through [WalletTopUp.debugFlowOverride]
    // - keep them off the method chooser.
    if (!WalletTopUp.flowOverrideActive) {
      if (!WalletTopUp.canAttemptPayment) return;
      final route = await showPaymentRouteSheet(
        context,
        amountPaise: amount * 100,
        title: 'Add money via',
      );
      if (route == null || !mounted) return;
      if (route == 'card') {
        method = PaymentMethod.card;
      } else if (route == 'gpay' ||
          route == 'phonepe' ||
          route == 'paytm' ||
          route == 'whatsapp') {
        method = PaymentMethod.upi;
        upiApp = route;
      } else {
        method = PaymentMethod.upi;
        upiApp = null;
      }
      final p = (ProfileStore.instance.phone ?? '').trim();
      final hasPhone = p.isNotEmpty && ProfileStore.validatePhone(p) == null;
      if (!hasPhone) {
        final phone = await _askMobileNumber();
        if (phone == null || !mounted) return;
        await ProfileStore.instance.updatePhone(phone);
      }
    }
    setState(() => _processing = true);
    try {
      final result = await WalletTopUp.run(
        amount,
        method: method,
        upiApp: upiApp,
      );
      if (!mounted) return;
      if (result.status == WalletTopUpStatus.offline) return;
      if (result.status == WalletTopUpStatus.success) {
        if (!result.duplicate && result.paymentId != null) {
          WalletStore.instance.addPaise(
            result.creditedPaise ?? amount * 100,
            label: 'Wallet top-up',
            txnId: result.paymentId,
          );
        }
        // Server is authoritative - pull the fresh balance + history.
        if (CustomerIdentity.networkEnabled) {
          await WalletStore.instance.load();
        }
        if (mounted) showOxroSnack(context, 'Payment Successful');
        return;
      }
      if (result.status == WalletTopUpStatus.cancelled) {
        showOxroSnack(context, 'Payment cancelled');
        return;
      }
      showOxroSnack(
        context,
        result.message ??
            (result.status == WalletTopUpStatus.pending
                ? 'Payment is being confirmed'
                : 'Payment Failed'),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<String?> _askMobileNumber() async {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _WalletMobileSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,

      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),

            child: OxroPullToRefresh(
              onRefresh: () => WalletStore.instance.refresh(),
              child: CustomScrollView(
                key: const ValueKey('wallet_scroll'),
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,

                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),

                    sliver: SliverToBoxAdapter(
                      child: ListenableBuilder(
                        listenable: WalletStore.instance,

                        builder: (context, _) {
                          final store = WalletStore.instance;

                          final txs = store.txs;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,

                            children: [
                              _buildHeader(context),

                              const SizedBox(height: 20),

                              _buildWalletCard(context, store.balancePaise),

                              const SizedBox(height: 24),

                              _buildTopUpSection(),

                              const SizedBox(height: 28),

                              _buildTransactions(context, txs),

                              const SizedBox(height: 24),

                              _buildNoteCard(),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        Material(
          color: _surface,

          shape: const CircleBorder(),

          child: InkWell(
            customBorder: const CircleBorder(),

            onTap: () => Navigator.of(context).maybePop(),

            child: Container(
              width: 42,

              height: 42,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                border: Border.all(color: _outline),
              ),

              child: const Icon(Icons.arrow_back, color: Color(0xFF191B25)),
            ),
          ),
        ),

        const SizedBox(width: 12),

        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(
                'OXRO Money',

                maxLines: 1,

                overflow: TextOverflow.ellipsis,

                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',

                  fontSize: 22,

                  height: 1.25,

                  fontWeight: FontWeight.w700,

                  letterSpacing: -0.25,

                  color: Color(0xFF191B25),
                ),
              ),

              SizedBox(height: 4),

              Row(
                children: [
                  SizedBox(
                    width: 16,

                    child: Divider(color: _primary, thickness: 2),
                  ),

                  SizedBox(width: 7),

                  Flexible(
                    child: Text(
                      'PREMIUM MONEY',

                      maxLines: 1,

                      overflow: TextOverflow.ellipsis,

                      style: TextStyle(
                        fontSize: 11,

                        letterSpacing: 0.8,

                        fontWeight: FontWeight.w600,

                        color: _muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(width: 8),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),

          decoration: BoxDecoration(
            color: const Color(0xFFDCF7E8),

            borderRadius: BorderRadius.circular(30),
          ),

          child: const Row(
            mainAxisSize: MainAxisSize.min,

            children: [
              Icon(Icons.circle, size: 8, color: _success),

              SizedBox(width: 6),

              Text(
                'ACTIVE',

                style: TextStyle(
                  color: Color(0xFF074D2E),

                  fontSize: 11,

                  fontWeight: FontWeight.w700,

                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWalletCard(BuildContext context, int balancePaise) {
    return Container(
      key: const ValueKey('wallet_balance'),

      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),

        gradient: const LinearGradient(
          begin: Alignment.topLeft,

          end: Alignment.bottomRight,

          colors: [_primary, _primaryBright],
        ),

        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.22),

            blurRadius: 22,

            offset: const Offset(0, 10),
          ),
        ],
      ),

      child: Stack(
        children: [
          Positioned(
            right: -34,

            top: -42,

            child: Container(
              width: 150,

              height: 150,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.10),

                  width: 18,
                ),
              ),
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Row(
                children: [
                  Container(
                    width: 46,

                    height: 46,

                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),

                      borderRadius: BorderRadius.circular(12),
                    ),

                    child: const Icon(
                      Icons.account_balance_wallet,

                      color: Colors.white,

                      size: 25,
                    ),
                  ),

                  const SizedBox(width: 12),

                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        Text(
                          'OXRO Balance',

                          style: TextStyle(
                            color: Colors.white,

                            fontSize: 16,

                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        SizedBox(height: 3),

                        Text(
                          'Available to spend',

                          style: TextStyle(
                            color: Color(0xFFDFE3FF),

                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Icon(
                    Icons.verified_user,

                    color: Color(0xFFDFE3FF),

                    size: 17,
                  ),

                  const SizedBox(width: 5),

                  const Flexible(
                    child: Text(
                      'SECURED',

                      maxLines: 1,

                      overflow: TextOverflow.ellipsis,

                      style: TextStyle(
                        color: Color(0xFFDFE3FF),

                        fontSize: 11,

                        fontWeight: FontWeight.w700,

                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),

              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: balancePaise.toDouble()),

                duration: Duration(
                  milliseconds: MediaQuery.disableAnimationsOf(context)
                      ? 0
                      : 650,
                ),

                curve: Curves.easeOutCubic,

                builder: (context, value, _) {
                  final paise = value.round();

                  return Text(
                    Money.inr(paise),

                    style: const TextStyle(
                      color: Colors.white,

                      fontSize: 34,

                      height: 1.1,

                      fontWeight: FontWeight.w700,

                      letterSpacing: -0.6,

                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  );
                },
              ),

              const SizedBox(height: 8),

              const Text(
                'Use at checkout - Balance never expires',

                style: TextStyle(color: Color(0xFFDFE3FF), fontSize: 13),
              ),

              const SizedBox(height: 20),

              Divider(color: Colors.white.withValues(alpha: 0.18), height: 1),

              const SizedBox(height: 14),

              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 320;

                  return Row(
                    children: [
                      const Icon(Icons.bolt, color: Colors.white, size: 19),

                      const SizedBox(width: 6),

                      const Expanded(
                        child: Text(
                          'Instant top-up',

                          maxLines: 1,

                          overflow: TextOverflow.ellipsis,

                          style: TextStyle(
                            color: Colors.white,

                            fontSize: 13,

                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),

                      SizedBox(width: compact ? 6 : 8),

                      FilledButton.icon(
                        key: const ValueKey('wallet_send_money'),

                        onPressed: () {
                          _selectPreset(100);

                          FocusScope.of(context).unfocus();
                        },

                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,

                          foregroundColor: _primary,

                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 10 : 14,

                            vertical: 10,
                          ),

                          shape: const StadiumBorder(),

                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),

                        icon: Icon(Icons.send, size: compact ? 14 : 16),

                        label: Text(
                          'Send Money',

                          style: TextStyle(
                            fontWeight: FontWeight.w700,

                            fontSize: compact ? 12 : 14,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopUpSection() {
    const amounts = [100, 200, 500, 1000];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,

          child: Row(
            children: [
              for (final amount in amounts) ...[
                _presetButton(amount),

                const SizedBox(width: 8),
              ],
            ],
          ),
        ),

        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),

                decoration: BoxDecoration(
                  color: _surface,

                  borderRadius: BorderRadius.circular(16),

                  border: Border.all(color: _outline),
                ),

                child: Row(
                  children: [
                    const Text(
                      'Rs ',

                      style: TextStyle(
                        fontSize: 18,

                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(width: 9),

                    Expanded(
                      child: TextField(
                        key: const ValueKey('wallet_amount'),

                        controller: _amtCtrl,

                        keyboardType: TextInputType.number,

                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],

                        onChanged: (_) =>
                            setState(() => _selectedPreset = null),

                        decoration: const InputDecoration(
                          border: InputBorder.none,

                          hintText: 'Custom amount (Rs 10-Rs 50,000)',

                          hintStyle: TextStyle(color: _muted, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(width: 9),

            SizedBox(
              height: 54,

              child: FilledButton(
                key: const ValueKey('wallet_add_custom'),

                onPressed: _processing ? null : _addCustom,

                style: FilledButton.styleFrom(
                  backgroundColor: _primary,

                  foregroundColor: Colors.white,

                  padding: const EdgeInsets.symmetric(horizontal: 18),

                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),

                child: _processing
                    ? const SizedBox(
                        width: 18,

                        height: 18,

                        child: CircularProgressIndicator(
                          strokeWidth: 2,

                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        '+ Add',

                        style: TextStyle(
                          fontSize: 15,

                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _presetButton(int amount) {
    final selected = _selectedPreset == amount;

    return InkWell(
      key: ValueKey('wallet_add_$amount'),

      onTap: () => _add(amount),

      borderRadius: BorderRadius.circular(12),

      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),

        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),

        decoration: BoxDecoration(
          color: selected ? _primary : _surface,

          borderRadius: BorderRadius.circular(12),

          border: Border.all(color: selected ? _primary : _outline),

          boxShadow: [
            if (!selected)
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.035),

                blurRadius: 5,

                offset: const Offset(0, 2),
              ),
          ],
        ),

        child: Text(
          'Rs $amount',

          style: TextStyle(
            color: selected ? Colors.white : const Color(0xFF191B25),

            fontSize: 13,

            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildTransactions(BuildContext context, List<WalletTx> txs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Row(
          children: [
            const Text(
              'Transactions',

              style: TextStyle(
                fontSize: 18,

                fontWeight: FontWeight.w700,

                color: Color(0xFF191B25),
              ),
            ),

            const SizedBox(width: 12),

            const Expanded(child: Divider(color: _outline)),

            const SizedBox(width: 12),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),

              decoration: BoxDecoration(
                color: const Color(0xFFEDEDFB),

                borderRadius: BorderRadius.circular(20),
              ),

              child: Text(
                '${txs.length}',

                style: const TextStyle(
                  fontSize: 13,

                  fontWeight: FontWeight.w600,

                  color: _muted,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        if (txs.isEmpty)
          _transactionCard(
            key: const ValueKey('wallet_empty'),

            icon: Icons.account_balance_wallet,

            title: 'No transactions yet',

            subtitle: 'Top up to get started',
          )
        else
          ...txs.map((t) => _txTile(t)),
      ],
    );
  }

  Widget _txTile(WalletTx t) {
    final credit = t.amount >= 0;

    final amountText = t.amountPaise != null
        ? Money.inr(t.amountPaise!.abs())
        : Product.inr(t.amount.abs());

    final date =
        '${t.date.day}/${t.date.month} - ${t.date.hour.toString().padLeft(2, '0')}:${t.date.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),

      child: _transactionCard(
        key: ValueKey('wallet_tx_${t.id}'),

        icon: credit ? Icons.bolt : Icons.north_east_rounded,

        title: t.label,

        subtitle: credit ? 'Instant UPI - $date' : date,

        trailing: '${credit ? '+' : '-'}$amountText',

        credit: credit,
      ),
    );
  }

  Widget _transactionCard({
    Key? key,

    required IconData icon,

    required String title,

    required String subtitle,

    String? trailing,

    bool credit = true,
  }) {
    final accent = credit ? _primary : const Color(0xFFB23A48);

    return Container(
      key: key,

      width: double.infinity,

      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _surface,

        borderRadius: BorderRadius.circular(18),

        border: Border.all(color: _outline),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),

            blurRadius: 7,

            offset: const Offset(0, 2),
          ),
        ],
      ),

      child: Row(
        children: [
          Container(
            width: 42,

            height: 42,

            decoration: const BoxDecoration(
              color: _surfaceLow,

              shape: BoxShape.circle,
            ),

            child: Icon(icon, color: accent, size: 21),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  title,

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  style: const TextStyle(
                    fontSize: 15,

                    fontWeight: FontWeight.w600,

                    color: Color(0xFF191B25),
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  subtitle,

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  style: const TextStyle(fontSize: 13, color: _muted),
                ),
              ],
            ),
          ),

          if (trailing != null) ...[
            const SizedBox(width: 8),

            Text(
              trailing,

              style: TextStyle(
                color: credit ? _success : const Color(0xFF191B25),

                fontSize: 13,

                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNoteCard() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(18),

      decoration: BoxDecoration(
        color: _surfaceLow,

        borderRadius: BorderRadius.circular(18),
      ),

      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: _primary, size: 19),

              SizedBox(width: 8),

              Text(
                'Note',

                style: TextStyle(
                  fontSize: 18,

                  fontWeight: FontWeight.w700,

                  color: Color(0xFF191B25),
                ),
              ),
            ],
          ),

          SizedBox(height: 13),

          Text(
            'Money added has an expiry of 1 year',

            style: TextStyle(fontSize: 14, color: Color(0xFF191B25)),
          ),

          SizedBox(height: 9),

          Text(
            'Balance can not be transferred to a bank account as per RBI guidelines',

            style: TextStyle(fontSize: 13, height: 1.45, color: _muted),
          ),

          SizedBox(height: 8),

          Text(
            'Oxro Money can be used exclusively on Oxro.',

            style: TextStyle(fontSize: 13, color: _muted),
          ),
        ],
      ),
    );
  }
}

class _WalletMobileSheet extends StatefulWidget {
  const _WalletMobileSheet();

  @override
  State<_WalletMobileSheet> createState() => _WalletMobileSheetState();
}

class _WalletMobileSheetState extends State<_WalletMobileSheet> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: ProfileStore.instance.phone ?? '');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _ctrl.text.trim();
    final err = ProfileStore.validatePhone(value);
    if (err != null || value.isEmpty) {
      setState(() => _error = err ?? 'Enter valid 10-digit mobile');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Mobile number for payment',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Razorpay needs this to continue securely.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('wallet_phone_input'),
            controller: _ctrl,
            autofocus: true,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: '10-digit mobile number',
              counterText: '',
              errorText: _error,
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('wallet_phone_continue'),
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0F172A),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Continue to payment'),
            ),
          ),
        ],
      ),
    );
  }
}
