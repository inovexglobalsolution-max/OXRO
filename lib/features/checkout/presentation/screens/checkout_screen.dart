import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:oxro/app/api/api_client.dart';
import 'package:flutter/services.dart';

import 'package:oxro_pricing/oxro_pricing.dart';

import 'package:oxro/features/bag/presentation/widgets/bag_schedule_card.dart';
import 'package:oxro/app/router/oxro_routes.dart';
import 'package:oxro/app/theme/app_colors.dart';
import 'package:oxro/app/theme/responsive.dart';
import 'package:oxro/app/widgets/oxro_snack.dart';
import 'package:oxro/features/address/data/address_store.dart';
import 'package:oxro/features/account/data/profile_store.dart';
import 'package:oxro/features/address/presentation/screens/address_selection_screen.dart';
import 'package:oxro/features/address/presentation/widgets/address_required_dialog.dart';
import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/app/api/customer_identity.dart';
import 'package:oxro/app/repositories/order_repo.dart';
import 'package:oxro/app/repositories/smart_change_repo.dart';
import 'package:oxro/features/checkout/data/payment_gateway.dart';
import 'package:oxro/features/checkout/data/upi_payment_service.dart';
import 'package:oxro/features/checkout/presentation/widgets/upi_payment_sheet.dart';
import 'package:oxro/features/checkout/presentation/screens/payment_method_screen.dart';
import 'package:oxro/features/checkout/presentation/widgets/foundation_card.dart';
import 'package:oxro/features/checkout/data/payment_store.dart';
import 'package:oxro/features/coupons/presentation/screens/coupons_screen.dart';
import 'package:oxro/features/home/data/home_data.dart';
import 'package:oxro/features/orders/data/bill_summary.dart';
import 'package:oxro/features/orders/data/order_pricing.dart';
import 'package:oxro/features/orders/data/order_store.dart';
import 'package:oxro/features/orders/presentation/screens/tracking_screen.dart';
import 'package:oxro/features/pricing/data/pricing_config_store.dart';
import 'package:oxro/features/restaurants/data/restaurant_repo.dart';
import 'package:oxro/features/wallet/data/wallet_store.dart';

// Reference checkout palette - warm cream + OXRO orange.
const _ckCanvas = Color(0xFFF6F8FF);
const _ckSurface = Colors.white;
const _ckInk = Color(0xFF002E69);
const _ckBody = Color(0xFF261814);
const _ckMuted = Color(0xFF59413A);
const _ckAccent = Color(0xFF0051AF);
const _ckAccentDeep = Color(0xFF002E69);
const _ckTint = Color(0xFFECF0FF);
const _ckLine = Color(0xFFADC6FF);
const _ckGreen = Color(0xFF15803D);
const _ckGold = Color(0xFFFF9E0B);
const _ckRust = Color(0xFF9B2F00);

/// 15 Checkout - reference-aligned, premium warm.
/// CTA, selected states and key numbers. Collapsible payment methods,
/// cascading entrance, press-scale and an animated total.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entry;
  late final AnimationController _press;
  bool _placing = false;
  String? _orderAttemptId;
  bool _billOpen = true;
  BillSummary? _billSummary;
  String? _quoteSignature;

  @override
  void initState() {
    super.initState();
    _entry = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..forward();
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      lowerBound: 0.96,
      upperBound: 1.0,
    )..value = 1.0;
    CartStore.instance.addListener(_quoteChanged);
    PaymentStore.instance.addListener(_quoteChanged);
    _quoteChanged();
  }

  @override
  void dispose() {
    CartStore.instance.removeListener(_quoteChanged);
    PaymentStore.instance.removeListener(_quoteChanged);
    _entry.dispose();
    _press.dispose();
    super.dispose();
  }

  void _quoteChanged() {
    if (!mounted) return;
    if (!CustomerIdentity.networkEnabled &&
        OrderRepo.debugQuoteOverride == null) {
      return;
    }
    final pay = PaymentStore.instance;
    final cart = CartStore.instance;
    final distance =
        RestaurantRepo.byId(cart.restaurantId ?? '')?.distanceKm ?? 0.0;
    final signature =
        '${pay.itemsTotal}|${pay.method.name}|$distance|${pay.tipPaise}|${pay.discount}';
    if (signature == _quoteSignature) return;
    _quoteSignature = signature;
    unawaited(_loadBillSummary(distance, signature: signature));
  }

  Future<void> _loadBillSummary(double distanceKm, {String? signature}) async {
    final sig = signature ?? _quoteSignature;
    for (var attempt = 0; attempt < 3; attempt++) {
      if (!mounted || sig != _quoteSignature) return;
      final pay = PaymentStore.instance;
      final summary = await OrderRepo().quoteBill(
        products: [
          for (final l in CartStore.instance.lines)
            for (var i = 0; i < l.qty; i++)
              {'id': l.product.id, 'price': l.product.price},
        ],
        distanceKm: distanceKm,
        paymentMethod: pay.method.name,
        tipPaise: pay.tipPaise,
        discountPaise: pay.discount * 100,
        restaurantId: CartStore.instance.restaurantId,
      );
      if (!mounted || sig != _quoteSignature) return;
      if (summary != null) {
        setState(() => _billSummary = summary);
        return;
      }
      if (attempt < 2) {
        await Future<void>.delayed(
          Duration(milliseconds: attempt == 0 ? 500 : 1000),
        );
      }
    }
    if (!mounted || sig != _quoteSignature) return;
    setState(() => _billSummary = null);
  }

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  Future<void> _openPaymentMethods() async {
    final autoPay = await pushScreen<bool>(
      context,
      const PaymentMethodScreen(),
    );
    if (!mounted) return;
    setState(() {});
    if (autoPay == true) {
      await _placeOrder();
    }
  }

  void _toggleBill() {
    HapticFeedback.selectionClick();
    setState(() => _billOpen = !_billOpen);
  }

  Future<void> _retryBill() async {
    _quoteSignature = null;
    _quoteChanged();
    // Give the quote fetch (with its own retries) time to complete.
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!mounted) return;
      if (_billSummary != null) return;
      if (OrderRepo.lastQuoteError != null && i >= 8) break;
    }
  }

  BillSummary _localBillSummary(PaymentStore pay) {
    final q = pay.quote;
    final total = q.grandTotalPaise + pay.donationPaise;
    return BillSummary(
      itemTotalPaise: q.itemSubtotalPaise,
      foodGstPaise: 0,
      deliveryPartnerFeePaise: q.deliveryFeePaise,
      deliveryGstPaise: 0,
      platformFeePaise: q.platformFeePaise,
      platformGstPaise: 0,
      payOnDeliveryFeePaise: 0,
      payOnDeliveryGstPaise: 0,
      totalGstPaise: q.taxPaise,
      productDiscountPaise: q.discountPaise,
      smallCartFeePaise: q.smallCartFeePaise,
      packagingPaise: q.packagingPaise,
      otherChargesPaise: q.smallCartFeePaise + q.platformFeePaise,
      grandTotalPaise: q.grandTotalPaise,
      cashRoundOffPaise: 0,
      finalAmountPayablePaise: total,
      paymentMethod: pay.method.name,
    );
  }

  Widget _in(double start, Widget child) {
    return AnimatedBuilder(
      animation: _entry,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(
          ((_entry.value - start) / (1 - start)).clamp(0.0, 1.0),
        );
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }

  Future<void> _openOffers() async {
    final applied = await pushScreen<bool>(context, const CouponsScreen());
    if (!mounted || applied != true) return;
    setState(() {});
  }

  void _removeCoupon() {
    PaymentStore.instance.clearCoupon();
    setState(() {});
    showOxroSnack(context, 'Coupon removed');
  }

  Future<void> _placeOrder() async {
    if (_placing) return;
    // Empty-bag guard: never charge shipping on zero items.
    if (CartStore.instance.count == 0) {
      if (!mounted) return;
      showOxroSnack(context, 'Your bag is empty - add items first.');
      return;
    }
    // Address guard: specific popup, then 14 screen on confirmation.
    final issue = AddressStore.instance.issue;
    if (issue != AddressIssue.none) {
      final go = await showAddressRequiredDialog(context, issue);
      if (!mounted) return;
      if (go) pushScreen(context, const AddressSelectionScreen());
      return;
    }
    setState(() => _placing = true);
    ChargeResult? onlineCharge;
    try {
      final method = PaymentStore.instance.method;
      final pay = PaymentStore.instance;
      final serverBacked = CustomerIdentity.networkEnabled;
      if (serverBacked && _billSummary == null) {
        await _retryBill();
        if (!mounted) return;
      }
      if (serverBacked && _billSummary == null) {
        if (!mounted) return;
        setState(() => _placing = false);
        await _showOrderFailure(
          'Bill could not be confirmed. Please retry before placing the order.',
        );
        return;
      }
      final chargePaise = serverBacked
          ? _billSummary!.finalAmountPayablePaise + pay.donationPaise
          : pay.toPayPaise;
      if (method != PaymentMethod.cod && method != PaymentMethod.wallet) {
        _orderAttemptId ??= _newOrderAttemptId();
        final cartForQuote = CartStore.instance;
        final restaurantIdForQuote = cartForQuote.restaurantId;
        final quoteProducts = [
          for (final l in cartForQuote.lines)
            for (var i = 0; i < l.qty; i++)
              {
                'id': l.product.id,
                'name': l.product.name,
                'price': l.product.price,
              },
        ];
        if (method == PaymentMethod.upi &&
            pay.upiApp != null &&
            pay.upiApp!.isNotEmpty) {
          final upiApp = pay.upiApp!;
          final create = await UpiPaymentService.instance.create(
            quoteInputs: {
              'products': quoteProducts,
              'distanceKm':
                  RestaurantRepo.byId(restaurantIdForQuote ?? '')?.distanceKm ??
                  1.0,
              'paymentMethod': 'upi',
              'tipPaise': pay.tipPaise,
              'discountPaise': pay.discount * 100,
              'donationPaise': pay.donationPaise,
              'restaurantId': restaurantIdForQuote,
              'restaurantName': cartForQuote.restaurantName,
              'orderId': _orderAttemptId,
              'cutleryOptIn': cartForQuote.cutleryOptIn,
              'instructions': cartForQuote.instructions.isEmpty
                  ? null
                  : cartForQuote.instructions,
              'deliveryAddressSnapshot': AddressStore.instance.address
                  ?.toOrderSnapshot(),
              'firstname': ProfileStore.instance.name,
              'email': ProfileStore.instance.email,
              'phone': ProfileStore.instance.phone,
            },
            upiApp: upiApp,
            orderId: _orderAttemptId,
          );
          if (!create.ok ||
              create.txnid == null ||
              create.intentUriData == null) {
            if (!mounted) return;
            setState(() => _placing = false);
            showOxroSnack(
              context,
              create.error ?? 'Could not start UPI payment.',
            );
            return;
          }
          final launched = await UpiPaymentService.instance.launch(
            intentUriData: create.intentUriData!,
            upiApp: upiApp,
          );
          if (!launched) {
            if (!mounted) return;
            setState(() => _placing = false);
            showOxroSnack(
              context,
              'Could not open UPI app. Please try another app.',
            );
            return;
          }
          if (!CustomerIdentity.networkEnabled) {
            final mockSuccess = UpiPaymentService.instance.isDebugSuccess;
            if (!mounted) return;
            if (mockSuccess) {
              _orderAttemptId = null;
              cartForQuote.clear();
              PaymentStore.instance.clearCoupon();
              PaymentStore.instance.setTipPaise(0);
              PaymentStore.instance.setDonationPaise(0);
              setState(() => _placing = false);
              replaceScreen(context, _PaymentResult(orderId: create.txnid!));
              return;
            }
            setState(() => _placing = false);
            await _showPaymentFailure();
            return;
          }
          if (!mounted) return;
          final sheetResult = await showModalBottomSheet<UpiSheetResult>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.white,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            builder: (_) => UpiPaymentSheet(
              txnid: create.txnid!,
              amountPaise: create.amountPaise ?? chargePaise,
              upiLabel: pay.paymentLabel,
            ),
          );
          if (!mounted) return;
          if (sheetResult == UpiSheetResult.success) {
            final status = await UpiPaymentService.instance.status(
              create.txnid!,
            );
            if (status.isSuccess) {
              _orderAttemptId = null;
              await OrderStore.instance.load();
              await WalletStore.instance.load();
              if (!mounted) return;
              cartForQuote.clear();
              PaymentStore.instance.clearCoupon();
              PaymentStore.instance.setTipPaise(0);
              PaymentStore.instance.setDonationPaise(0);
              replaceScreen(
                context,
                _PaymentResult(orderId: status.orderId ?? create.txnid!),
              );
              return;
            }
          }
          if (!mounted) return;
          setState(() => _placing = false);
          if (sheetResult == UpiSheetResult.cancelled || sheetResult == null) {
            showOxroSnack(
              context,
              'Payment not completed. Your order was not placed.',
            );
          } else {
            showOxroSnack(
              context,
              'Payment not confirmed yet. If money was debited, it will be confirmed after verification.',
            );
          }
          return;
        }
        final charge = await PaymentGateway.instance.charge(
          method,
          chargePaise,
          context: context,
          oxroOrderId: _orderAttemptId,
          quoteInputs: {
            'products': quoteProducts,
            'distanceKm':
                RestaurantRepo.byId(restaurantIdForQuote ?? '')?.distanceKm ??
                1.0,
            'paymentMethod': method.name,
            'tipPaise': pay.tipPaise,
            'discountPaise': pay.discount * 100,
            'donationPaise': pay.donationPaise,
            'restaurantId': restaurantIdForQuote,
          },
        );
        if (!charge.success) {
          if (!mounted) return;
          setState(() => _placing = false);
          await _showPaymentFailure();
          return;
        }
        onlineCharge = charge;
        if (charge.upiIntentLaunched) {
          if (!mounted) return;
          setState(() => _placing = false);
          showOxroSnack(
            context,
            'Could not verify this payment. Please use a verified payment option.',
          );
          return;
        }
        final hasVerifiedProof =
            (charge.razorpayOrderId?.isNotEmpty ?? false) &&
            (charge.razorpayPaymentId?.isNotEmpty ?? false) &&
            (charge.razorpaySignature?.isNotEmpty ?? false);
        if (!hasVerifiedProof) {
          if (!mounted) return;
          setState(() => _placing = false);
          showOxroSnack(
            context,
            'Payment could not be verified. Please try again.',
          );
          return;
        }
      }
      if (!serverBacked &&
          method == PaymentMethod.wallet &&
          pay.toPayPaise > 0) {
        final ok = WalletStore.instance.deductPaise(
          pay.toPayPaise,
          label: 'Order payment',
        );
        if (!ok) {
          if (!mounted) return;
          setState(() => _placing = false);
          showOxroSnack(context, 'Insufficient wallet balance - top up');
          return;
        }
      }
      if (!mounted) return;
      final cart = CartStore.instance;
      final restaurantId = cart.restaurantId;
      final restaurantName = cart.restaurantName;
      final instructions = cart.instructions.isEmpty ? null : cart.instructions;
      final cutleryOptIn = cart.cutleryOptIn;
      final snapshot = [
        for (final l in cart.lines)
          for (var i = 0; i < l.qty; i++) l.product,
      ];
      final q = pay.quote;
      final donation = pay.donationPaise;
      final s = serverBacked ? _billSummary : null;
      final bill = OrderBill(
        itemSubtotalPaise: s?.itemTotalPaise ?? q.itemSubtotalPaise,
        packagingPaise: s?.packagingPaise ?? q.packagingPaise,
        deliveryPaise: s?.deliveryPartnerFeePaise ?? q.deliveryFeePaise,
        platformFeePaise: s?.platformFeePaise ?? q.platformFeePaise,
        smallCartFeePaise: s?.smallCartFeePaise ?? q.smallCartFeePaise,
        taxPaise: s?.totalGstPaise ?? q.taxPaise,
        tipPaise: q.tipPaise,
        discountPaise: s?.productDiscountPaise ?? q.discountPaise,
        grandTotalPaise: (s?.grandTotalPaise ?? q.grandTotalPaise) + donation,
        configVersion: s?.configVersion ?? q.configVersion,
        donationPaise: donation,
      );
      final billMap = <String, dynamic>{
        'itemSubtotalPaise': bill.itemSubtotalPaise,
        'packagingPaise': bill.packagingPaise,
        'deliveryPaise': bill.deliveryPaise,
        'platformFeePaise': bill.platformFeePaise,
        'smallCartFeePaise': bill.smallCartFeePaise,
        'taxPaise': bill.taxPaise,
        'tipPaise': bill.tipPaise,
        'discountPaise': bill.discountPaise,
        'grandTotalPaise': bill.grandTotalPaise,
        'configVersion': bill.configVersion,
        'donationPaise': bill.donationPaise,
      };
      final scTxn = pay.hasCodSmartChange ? pay.codTxnId : null;
      final id = _orderAttemptId ??= _newOrderAttemptId();
      if (scTxn != null) {
        try {
          await SmartChangeRepo.instance.linkOrder(txnId: scTxn, orderId: id);
        } catch (_) {
          if (!mounted) return;
          setState(() => _placing = false);
          await showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              key: const ValueKey('smart_change_failed'),
              title: const Text('Smart Change failed'),
              content: const Text('Could not link Smart Change.'),
              actions: [
                FilledButton(
                  key: const ValueKey('smart_change_failed_ok'),
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
          return;
        }
      }
      if (serverBacked) {
        final placed = await _placeServerOrder(
          orderId: id,
          products: snapshot,
          paymentMethod: method,
          bill: billMap,
          distanceKm:
              RestaurantRepo.byId(restaurantId ?? '')?.distanceKm ?? 0.0,
          restaurantId: restaurantId,
          restaurantName: restaurantName,
          instructions: instructions,
          cutleryOptIn: cutleryOptIn,
          smartChangeTxnId: scTxn,
          paymentProof: onlineCharge == null
              ? null
              : {
                  'razorpayOrderId': onlineCharge.razorpayOrderId,
                  'razorpayPaymentId': onlineCharge.razorpayPaymentId,
                  'razorpaySignature': onlineCharge.razorpaySignature,
                },
        );
        if (!mounted) return;
        if (!placed) {
          await _showOrderFailure(
            'Order could not be placed. Your bag and wallet were not changed. '
            'Try again or choose another method.',
          );
          return;
        }
        _orderAttemptId = null;
        if (scTxn != null) pay.clearCodSmartChange();
        await WalletStore.instance.load();
        if (!mounted) return;
        cart.clear();
        PaymentStore.instance.clearCoupon();
        PaymentStore.instance.setTipPaise(0);
        PaymentStore.instance.setDonationPaise(0);
        replaceScreen(context, _PaymentResult(orderId: id));
        return;
      }

      OrderStore.instance.placeOrder(
        id: id,
        products: snapshot,
        restaurantId: restaurantId,
        restaurantName: restaurantName,
        instructions: instructions,
        cutleryOptIn: cutleryOptIn,
        bill: bill,
        paymentMethod: PaymentStore.instance.method.name,
        deliveryAddressSnapshot: AddressStore.instance.address
            ?.toOrderSnapshot(),
      );
      if (scTxn != null) pay.clearCodSmartChange();
      _orderAttemptId = null;
      cart.clear();
      // Stale-coupon guard: next order starts with no promo.
      PaymentStore.instance.clearCoupon();
      PaymentStore.instance.setTipPaise(0);
      PaymentStore.instance.setDonationPaise(0);
      if (!mounted) return;
      replaceScreen(context, _PaymentResult(orderId: id));
    } catch (e) {
      if (!mounted) return;
      await _showOrderFailure(
        'Could not reach OXRO. Check your internet connection and try again.'
        '${kDebugMode ? ' (base: ${ApiClient().baseUrl} - $e)' : ''}',
      );
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  static String _newOrderAttemptId() =>
      'OXRO${DateTime.now().microsecondsSinceEpoch}${math.Random().nextInt(1000)}';

  Future<bool> _placeServerOrder({
    required String orderId,
    required List<Product> products,
    required PaymentMethod paymentMethod,
    required Map<String, dynamic> bill,
    required double distanceKm,
    String? restaurantId,
    String? restaurantName,
    String? instructions,
    bool? cutleryOptIn,
    String? smartChangeTxnId,
    Map<String, dynamic>? paymentProof,
  }) async {
    final body = <String, dynamic>{
      'orderId': orderId,
      'products': [for (final product in products) product.toJson()],
      'paymentMethod': paymentMethod.name,
      'bill': bill,
      'distanceKm': distanceKm,
    };
    if (paymentProof != null && paymentProof.isNotEmpty) {
      body.addAll(paymentProof);
    }
    final selectedCard = PaymentStore.instance.selectedCard;
    if (paymentMethod == PaymentMethod.card && selectedCard != null) {
      body['paymentMethodDetails'] = {
        'id': selectedCard.id,
        'type': selectedCard.type,
        'cardType': selectedCard.cardType,
        'brand': selectedCard.cardBrand,
        'last4': selectedCard.last4,
        'holderName': selectedCard.cardHolderName,
        'paymentToken': selectedCard.paymentToken ?? selectedCard.tokenId,
        'isDefault': selectedCard.isDefault,
      };
    }
    if (restaurantId != null) body['restaurantId'] = restaurantId;
    if (restaurantName != null) body['restaurantName'] = restaurantName;
    if (instructions != null) body['instructions'] = instructions;
    if (cutleryOptIn != null) body['cutleryOptIn'] = cutleryOptIn;
    if (smartChangeTxnId != null) body['smartChangeTxnId'] = smartChangeTxnId;
    final deliveryAddress = AddressStore.instance.address;
    if (deliveryAddress != null && deliveryAddress.hasCoordinates) {
      body['deliveryAddressSnapshot'] = deliveryAddress.toOrderSnapshot();
    }

    try {
      final placed = await OrderRepo().placeOrder(body);
      if (placed != null && OrderStore.instance.applyServerOrder(placed)) {
        return true;
      }
    } catch (e, st) {
      debugPrint('Checkout._placeServerOrder: $e\n$st');
    }

    // A previous request may have reached the server but lost its response.
    // Reuse the stable attempt id to resolve the duplicate safely.
    try {
      final remote = await OrderRepo().fetchOrders();
      if (remote != null) {
        for (final entry in remote) {
          if (entry is Map && entry['id'] == orderId) {
            return OrderStore.instance.applyServerOrder(
              Map<String, dynamic>.from(entry),
            );
          }
        }
      }
    } catch (e, st) {
      debugPrint('Checkout._placeServerOrder fetchOrders: $e\n$st');
      return false;
    }
    return false;
  }

  Future<void> _showOrderFailure(String message) async {
    if (!mounted) return;
    final retry = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('order_failed'),
        title: const Text('Order not placed'),
        content: Text(message),
        actions: [
          TextButton(
            key: const ValueKey('order_failed_change_method'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Change method'),
          ),
          FilledButton(
            key: const ValueKey('order_failed_retry'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
    if (retry == true && mounted) {
      if (CustomerIdentity.networkEnabled && _billSummary == null) {
        await _retryBill();
      }
      if (mounted) await _placeOrder();
    }
  }

  Future<void> _showPaymentFailure() async {
    final retry = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('payment_failed'),
        title: const Text('Payment failed'),
        content: const Text(
          'Your payment could not be completed. No money was deducted. '
          'Try again or choose another method.',
        ),
        actions: [
          TextButton(
            key: const ValueKey('payment_change_method'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Change method'),
          ),
          FilledButton(
            key: const ValueKey('payment_retry'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
    if (retry == true && mounted) await _placeOrder();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_ckTint, _ckCanvas, Colors.white],
              stops: [0, 0.5, 1],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _header(context),
                Expanded(
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      CartStore.instance,
                      AddressStore.instance,
                      PaymentStore.instance,
                      WalletStore.instance,
                      PricingConfigStore.instance,
                    ]),
                    builder: (context, _) {
                      final pay = PaymentStore.instance;
                      final addr = AddressStore.instance;
                      return Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: context.maxContentW,
                          ),
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(
                              context.padX,
                              2,
                              context.padX,
                              20,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _in(0.15, _summaryCard(pay)),
                                SizedBox(height: context.rs(12)),
                                _in(0.3, _addressCard(addr)),
                                SizedBox(height: context.rs(12)),
                                _in(0.4, _couponCard(pay)),
                                if (CartStore.instance.lines.isNotEmpty) ...[
                                  SizedBox(height: context.rs(12)),
                                  BagScheduleCard(
                                    schedule: CartStore.instance.bagSchedule,
                                    referenceStyle: true,
                                  ),
                                ],
                                SizedBox(height: context.rs(12)),
                                _in(0.5, _tipCard(pay)),
                                SizedBox(height: context.rs(12)),
                                _in(0.58, const OxroFoundationCard()),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                _bottomBar(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return _in(
      0,
      Padding(
        padding: EdgeInsets.fromLTRB(
          context.rs(8),
          context.rs(20),
          context.padX,
          12,
        ),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  key: const ValueKey('checkout_back'),
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: IconButton.styleFrom(
                    backgroundColor: _ckTint,
                    foregroundColor: _ckInk,
                  ),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    key: const ValueKey('checkout_header'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'SECURE CHECKOUT',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _ckAccent,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Checkout',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.font(22),
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                          color: _ckInk,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  key: const ValueKey('checkout_secure_badge'),
                  padding: EdgeInsets.symmetric(
                    horizontal: context.rs(8),
                    vertical: context.rs(4),
                  ),
                  decoration: BoxDecoration(
                    color: _ckTint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 12, color: _ckInk),
                      SizedBox(width: 4),
                      Text(
                        'SECURE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _ckInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _progressRail(context),
          ],
        ),
      ),
    );
  }

  Widget _progressRail(BuildContext context) {
    return Container(
      key: const ValueKey('checkout_progress'),
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.rs(12),
        vertical: context.rs(6),
      ),
      decoration: BoxDecoration(
        color: _ckSurface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _ckLine.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: _ckGreen, size: 15),
          const SizedBox(width: 4),
          const Text(
            'ADDRESS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: _ckInk,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: 0.6),
                duration: _reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, t, _) => LinearProgressIndicator(
                  value: t,
                  minHeight: 6,
                  backgroundColor: _ckTint,
                  color: _ckInk,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.lock_outline, color: _ckAccent, size: 15),
          const SizedBox(width: 4),
          const Text(
            'PAYMENT',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: _ckInk,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String label, {required IconData icon}) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Row(
        children: [
          Icon(icon, color: _ckRust, size: 16),
          const SizedBox(width: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: _ckInk,
            ),
          ),
        ],
      ),
    );
  }

  Widget _surfaceCard({Key? key, required Widget child, EdgeInsets? padding}) {
    return Container(
      key: key,
      padding: padding ?? EdgeInsets.all(context.rs(16)),
      decoration: BoxDecoration(
        color: _ckSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _ckLine.withValues(alpha: 0.6)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10002E69),
            blurRadius: 24,
            spreadRadius: -8,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _summaryCard(PaymentStore pay) {
    final itemLabel =
        '${pay.itemsCount} ${pay.itemsCount == 1 ? 'ITEM' : 'ITEMS'}';
    final restaurant = RestaurantRepo.byId(
      CartStore.instance.restaurantId ?? '',
    );
    final distance = restaurant?.distanceLabel;
    final deliveryLabel = distance == null
        ? 'Delivery partner fee'
        : 'Delivery partner fee · $distance';
    final local = _localBillSummary(pay);
    final summary = _billSummary ?? local;
    final isEstimate = _billSummary == null;
    return Container(
      key: const ValueKey('checkout_summary'),
      decoration: BoxDecoration(
        color: _ckSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _ckLine.withValues(alpha: 0.6)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10002E69),
            blurRadius: 24,
            spreadRadius: -8,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                context.rs(15),
                context.rs(14),
                context.rs(15),
                context.rs(13),
              ),
              decoration: const BoxDecoration(color: _ckSurface),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: context.rs(36),
                        height: context.rs(36),
                        decoration: const BoxDecoration(
                          color: _ckTint,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.receipt_long_rounded,
                          size: 19,
                          color: _ckAccentDeep,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: GestureDetector(
                          key: const ValueKey('checkout_bill_toggle'),
                          onTap: _toggleBill,
                          behavior: HitTestBehavior.opaque,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Flexible(
                                child: Text(
                                  'Bill Summary',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: _ckInk,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),
                              AnimatedRotation(
                                turns: _billOpen ? 0.5 : 0,
                                duration: _reduceMotion
                                    ? Duration.zero
                                    : const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                child: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: _ckAccentDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _ckTint,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          itemLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _ckAccentDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AnimatedSize(
                    duration: _reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: _billOpen
                        ? Column(
                            children: [
                              if (isEstimate)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          () {
                                            final reason =
                                                OrderRepo.lastQuoteError;
                                            return 'Couldn\u2019t load the bill from OXRO${reason == null ? '' : ' ($reason)'}.';
                                          }(),
                                          key: const ValueKey(
                                            'checkout_bill_unavailable',
                                          ),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: _ckMuted,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        key: const ValueKey(
                                          'checkout_bill_retry',
                                        ),
                                        onPressed: _retryBill,
                                        child: const Text('Retry'),
                                      ),
                                    ],
                                  ),
                                ),
                              _billRow(
                                'Item total',
                                Money.inr(summary.itemTotalPaise),
                              ),
                              if (summary.productDiscountPaise > 0)
                                _billRow(
                                  'Product discount',
                                  '-${Money.inr(summary.productDiscountPaise)}',
                                  valueColor: OxroColors.green,
                                ),
                              _billRow(
                                'GST (govt. taxes)',
                                Money.inr(summary.totalGstPaise),
                              ),
                              _billRow(
                                deliveryLabel,
                                Money.inr(summary.deliveryPartnerFeePaise),
                              ),
                              _billRow(
                                'Platform fee',
                                Money.inr(summary.platformFeePaise),
                              ),
                              if (summary.smallCartFeePaise > 0)
                                _billRow(
                                  'Small cart fee',
                                  Money.inr(summary.smallCartFeePaise),
                                ),
                              if (summary.hasPayOnDelivery)
                                _billRow(
                                  'Pay on delivery fee',
                                  Money.inr(summary.payOnDeliveryFeePaise),
                                ),
                              if (pay.tipPaise > 0)
                                _billRow(
                                  'Delivery partner tip',
                                  Money.inr(pay.tipPaise),
                                ),
                              if (pay.donationPaise > 0)
                                _billRow(
                                  'OXRO Foundation donation',
                                  Money.inr(pay.donationPaise),
                                ),
                              if (summary.productDiscountPaise > 0)
                                _billRow(
                                  'Coupon ${pay.coupon}',
                                  '-${Money.inr(summary.productDiscountPaise)}',
                                  valueColor: OxroColors.green,
                                ),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: _DashedLine(),
                              ),
                              _billRow(
                                'Grand Total',
                                Money.inr(summary.grandTotalPaise),
                                bold: true,
                              ),
                              if (summary.cashRoundOffPaise != 0)
                                _billRow(
                                  'Cash Round Off',
                                  Money.inr(summary.cashRoundOffPaise),
                                ),
                              _billRow(
                                'To pay',
                                Money.inr(summary.finalAmountPayablePaise),
                                valueColor: _ckAccent,
                                bold: true,
                              ),
                            ],
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addressCard(AddressStore addr) {
    final lines = addr.displayLine.split('\n');
    final title = lines.isNotEmpty ? lines.first : '';
    final subtitle = lines.length > 1 ? lines.skip(1).join(' ') : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel('DELIVER TO', icon: Icons.location_on_outlined),
        GestureDetector(
          key: const ValueKey('checkout_addr_row'),
          onTap: () async {
            pushScreen(context, const AddressSelectionScreen());
          },
          behavior: HitTestBehavior.opaque,
          child: _surfaceCard(
            padding: EdgeInsets.all(context.rs(13)),
            child: Row(
              children: [
                Container(
                  width: context.rs(42),
                  height: context.rs(42),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFECE7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.location_on,
                    size: 20,
                    color: _ckRust,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        addr.hasValid ? title : 'Add delivery address',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.font(15),
                          fontWeight: FontWeight.w600,
                          color: _ckBody,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        addr.hasValid
                            ? subtitle
                            : 'Tap to choose where we deliver',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: _ckMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (addr.hasValid)
                  const Icon(Icons.check_circle, color: _ckGreen, size: 18)
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: _ckAccentDeep,
                    size: 20,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _couponCard(PaymentStore pay) {
    final applied = pay.coupon.isNotEmpty;
    final saved = pay.discount;
    final benefit = saved > 0
        ? 'You save ${Money.inr(saved * 100)}'
        : pay.freeShip
        ? 'Free delivery applied'
        : 'Not eligible for this cart';
    return _surfaceCard(
      key: const ValueKey('checkout_offers_card'),
      padding: EdgeInsets.all(context.rs(13)),
      child: Column(
        children: [
          GestureDetector(
            key: const ValueKey('coupon_offers_link'),
            onTap: _openOffers,
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                Container(
                  width: context.rs(36),
                  height: context.rs(36),
                  decoration: const BoxDecoration(
                    color: Color(0xFFE7F2E9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.local_offer_rounded,
                    size: 17,
                    color: _ckGreen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'View all offers',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: _ckBody,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        applied
                            ? 'Swap or explore more savings'
                            : 'Tap to see coupons for this order',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: _ckMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: _ckAccentDeep.withValues(alpha: 0.72),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: _reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: applied
                ? Column(
                    children: [
                      const SizedBox(height: 11),
                      Container(
                        key: const ValueKey('checkout_applied_coupon'),
                        padding: EdgeInsets.fromLTRB(
                          context.rs(10),
                          context.rs(8),
                          context.rs(8),
                          context.rs(8),
                        ),
                        decoration: BoxDecoration(
                          color: _ckTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _ckLine),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.verified_rounded,
                              size: 17,
                              color: _ckAccentDeep,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Coupon ${pay.coupon}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: _ckAccentDeep,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    benefit,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: saved > 0 || pay.freeShip
                                          ? OxroColors.green
                                          : OxroColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              key: const ValueKey('checkout_coupon_remove'),
                              onTap: _removeCoupon,
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                width: context.rs(28),
                                height: context.rs(28),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _ckSurface,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: _ckLine),
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: context.rs(15),
                                  color: _ckAccentDeep,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    return _in(
      0.7,
      Container(
        decoration: const BoxDecoration(
          color: _ckSurface,
          border: Border(top: BorderSide(color: Color(0x66ADC6FF))),
        ),
        padding: EdgeInsets.fromLTRB(
          context.padX,
          context.rs(12),
          context.padX,
          context.rs(12),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                flex: 5,
                child: GestureDetector(
                  key: const ValueKey('checkout_pay_using_row'),
                  onTap: _openPaymentMethods,
                  behavior: HitTestBehavior.opaque,
                  child: ListenableBuilder(
                    listenable: PaymentStore.instance,
                    builder: (context, _) {
                      final pay = PaymentStore.instance;
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Payment Method',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w400,
                                    color: _ckMuted,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_up_rounded,
                                  size: 15,
                                  color: _ckMuted,
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              pay.paymentLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _ckBody,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _ckTint,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'CHANGE',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: _ckAccentDeep,
                                        ),
                                      ),
                                      SizedBox(width: 2),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 14,
                                        color: _ckAccentDeep,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ListenableBuilder(
                listenable: WalletStore.instance,
                builder: (context, _) {
                  final balance = WalletStore.instance.balancePaise;
                  if (balance <= 0) return const SizedBox.shrink();
                  return Container(
                    key: const ValueKey('pay_wallet'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _ckTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      Money.inr(balance),
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _ckAccentDeep,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 10),
              Container(width: 1, height: context.rs(52), color: _ckLine),
              const SizedBox(width: 10),
              Expanded(
                flex: 6,
                child: GestureDetector(
                  key: const ValueKey('checkout_place_order'),
                  onTapDown: (_) => _press.value = 0.96,
                  onTapUp: (_) => _press.value = 1.0,
                  onTapCancel: () => _press.value = 1.0,
                  onTap: () {
                    _press.value = 1.0;
                    HapticFeedback.mediumImpact();
                    _placeOrder();
                  },
                  behavior: HitTestBehavior.opaque,
                  child: ScaleTransition(
                    scale: _press,
                    child: Container(
                      alignment: Alignment.center,
                      padding: EdgeInsets.symmetric(
                        horizontal: context.rs(10),
                        vertical: context.rs(13),
                      ),
                      decoration: BoxDecoration(
                        color: _ckInk,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: _ckInk.withValues(alpha: 0.20),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: _placing
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.shopping_cart_outlined,
                                    size: 21,
                                    color: _ckGold,
                                  ),
                                  const SizedBox(width: 9),
                                  Container(
                                    width: 1,
                                    height: 24,
                                    color: Colors.white.withValues(alpha: 0.55),
                                  ),
                                  const SizedBox(width: 10),
                                  const Text(
                                    'Confirm Order',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 17,
                                    color: Colors.white,
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tipCard(PaymentStore pay) {
    const presets = [20, 30, 40, 50];
    final custom = pay.tip != 0 && !presets.contains(pay.tip);
    return _surfaceCard(
      key: const ValueKey('checkout_tip_card'),
      padding: EdgeInsets.all(context.rs(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'GRATITUDE CORNER',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: _ckAccent,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: _ckTint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'OPTIONAL',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: _ckAccentDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tip your delivery partner',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: _ckBody,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      "They'll get notified instantly. The full tip is "
                      'sent after delivery.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: _ckMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: EdgeInsets.only(top: context.rs(6)),
                child: const _GratitudeArt(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < presets.length; i++) ...[
                Expanded(
                  child: _tipChip(
                    key: ValueKey('tip_${presets[i]}'),
                    label: 'Rs ${presets[i]}',
                    selected: pay.tip == presets[i],
                    onTap: () {
                      HapticFeedback.selectionClick();
                      if (pay.tip == presets[i]) {
                        pay.setTipPaise(0);
                      } else {
                        pay.setTipPaise(presets[i] * 100);
                      }
                      setState(() {});
                    },
                  ),
                ),
                SizedBox(width: context.rs(2)),
              ],
              Expanded(
                child: _tipChip(
                  key: const ValueKey('tip_other'),
                  label: custom ? 'Rs ${pay.tip}' : 'Custom',
                  selected: custom,
                  onTap: () {
                    if (custom) {
                      HapticFeedback.selectionClick();
                      pay.setTipPaise(0);
                      setState(() {});
                      return;
                    }
                    _openCustomTip(pay);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openCustomTip(PaymentStore pay) async {
    const presets = [20, 30, 40, 50];
    final initial = presets.contains(pay.tip) ? 0 : pay.tip;
    final amount = await showDialog<int>(
      context: context,
      builder: (_) => _CustomTipDialog(initial: initial),
    );
    if (amount == null || !mounted) return;
    HapticFeedback.selectionClick();
    pay.setTipPaise(amount * 100);
    setState(() {});
  }

  Widget _tipChip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final narrow = context.isSmallPhone;
    return GestureDetector(
      key: key,
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: _reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 160),
        constraints: BoxConstraints(minWidth: narrow ? 34 : 40, minHeight: 38),
        padding: EdgeInsets.symmetric(horizontal: narrow ? 4 : 8, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? _ckInk : _ckSurface,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: selected ? _ckInk : _ckLine.withValues(alpha: 0.65),
          ),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.visible,
              style: TextStyle(
                fontSize: label.length > 5
                    ? (narrow ? 10.5 : 11)
                    : (narrow ? 11 : 12),
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : _ckInk,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _billRow(
    String label,
    String value, {
    String? note,
    Color? valueColor,
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: bold ? 16 : 13,
                    fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                    color: _ckBody,
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    note,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: _ckMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: bold ? 18 : 15,
              fontWeight: FontWeight.w600,
              color: valueColor ?? _ckInk,
            ),
          ),
        ],
      ),
    );
  }
}

/// 16 Payment Result - premium confirmation + tracking.
/// hand-drawn tick + confetti + staggered text/buttons (ref 16 1:1).
class _PaymentResult extends StatefulWidget {
  const _PaymentResult({required this.orderId});

  final String orderId;

  @override
  State<_PaymentResult> createState() => _PaymentResultState();
}

class _PaymentResultState extends State<_PaymentResult>
    with TickerProviderStateMixin {
  late final AnimationController _c;
  late final AnimationController _ambient;
  late final Animation<double> _pop;
  late final Animation<double> _ring1;
  late final Animation<double> _ring2;
  late final Animation<double> _tick;
  late final Animation<double> _confetti;
  late final Animation<double> _confetti2;
  late final Animation<double> _text;
  late final Animation<double> _shine;
  late final Animation<Offset> _btnSlide;
  Timer? _auto;
  bool _moved = false;

  static const _confettiColors = [
    OxroColors.primary,
    OxroColors.royalBlue,
    Colors.green,
    Color(0xFFFFC107),
    Color(0xFFE91E63),
  ];

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..forward();
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat(reverse: true);
    _pop = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.0, 0.45, curve: Curves.elasticOut),
    );
    _ring1 = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.1, 0.7, curve: Curves.easeOut),
    );
    _ring2 = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.25, 0.85, curve: Curves.easeOut),
    );
    _tick = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.35, 0.7, curve: Curves.easeOutCubic),
    );
    _confetti = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.3, 0.9, curve: Curves.easeOut),
    );
    _confetti2 = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.5, 1.0, curve: Curves.easeOut),
    );
    _shine = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.7, 1.0, curve: Curves.easeOut),
    );
    _text = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.5, 0.8, curve: Curves.easeOutCubic),
    );
    _btnSlide = Tween<Offset>(begin: const Offset(0, 0.6), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _c,
            curve: const Interval(0.6, 0.9, curve: Curves.easeOutCubic),
          ),
        );
    // Splash-style: 2s only, then auto -> Tracking (no manual Continue).
    _auto = Timer(const Duration(milliseconds: 2000), _openTracking);
  }

  void _openTracking() {
    if (_moved || !mounted) return;
    _moved = true;
    // Keep only the app root + tracking: back from tracking must not
    // land on this auto-advancing splash or the checkout/address flow.
    Navigator.of(context).pushAndRemoveUntil(
      OxroPageRoute(builder: (_) => TrackingScreen(orderId: widget.orderId)),
      (route) => route.isFirst,
    );
  }

  @override
  void dispose() {
    _auto?.cancel();
    _c.dispose();
    _ambient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _ambient,
                builder: (context, _) =>
                    CustomPaint(painter: _ResultBgPainter(_ambient.value)),
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(context.padX + 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      key: const ValueKey('payment_success_tick'),
                      animation: _c,
                      builder: (context, _) {
                        final circle = context.rs(96);
                        return SizedBox(
                          width: circle + 130,
                          height: circle + 130,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: circle + 44,
                                height: circle + 44,
                                decoration: BoxDecoration(
                                  color: Colors.green.withValues(alpha: 0.10),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              _ring(96 + 90 * _ring1.value, 1 - _ring1.value),
                              _ring(96 + 90 * _ring2.value, 1 - _ring2.value),
                              for (var i = 0; i < 22; i++)
                                _dot(i, _confetti.value, wide: true),
                              for (var i = 0; i < 10; i++)
                                _dot(
                                  i + 100,
                                  _confetti2.value * 0.9,
                                  wide: false,
                                ),
                              Transform.scale(
                                scale: _pop.value.clamp(0.01, 1.4),
                                child: Container(
                                  width: circle,
                                  height: circle,
                                  decoration: const BoxDecoration(
                                    color: Colors.green,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Color(0x5566BB6A),
                                        blurRadius: 30,
                                        offset: Offset(0, 12),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              CustomPaint(
                                size: Size.square(context.rs(52)),
                                painter: _CheckPainter(_tick.value),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    FadeTransition(
                      opacity: _text,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.4),
                          end: Offset.zero,
                        ).animate(_text),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Payment Successful!',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: OxroColors.charcoal,
                              ),
                            ),
                            const SizedBox(height: 4),
                            AnimatedBuilder(
                              animation: _text,
                              builder: (context, _) => Container(
                                height: 4,
                                width: 64 * _text.value,
                                decoration: BoxDecoration(
                                  gradient: OxroColors.gradient,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: OxroColors.pageBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: OxroColors.border),
                              ),
                              child: Text(
                                'Order ID: ${widget.orderId}',
                                key: const ValueKey('payment_order_id'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: OxroColors.charcoal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SlideTransition(
                      position: _btnSlide,
                      child: FadeTransition(
                        opacity: _text,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Auto-advance progress (2s splash feel).
                            TweenAnimationBuilder<double>(
                              key: const ValueKey('result_auto_bar'),
                              tween: Tween(begin: 0.0, end: 1.0),
                              duration: const Duration(milliseconds: 2000),
                              curve: Curves.linear,
                              builder: (context, v, _) => Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: OxroColors.border,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: v,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: OxroColors.gradient,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            _ShineBtn(
                              key: const ValueKey('result_track'),
                              label: 'Track Order',
                              shine: _shine,
                              onTap: () {
                                _auto?.cancel();
                                _openTracking();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ring(double size, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.green.withValues(alpha: 0.5 * opacity),
          width: 3,
        ),
      ),
    );
  }

  Widget _dot(int i, double t, {required bool wide}) {
    final n = wide ? 22 : 10;
    final angle = (i / n) * math.pi * 2 + (wide ? 0.3 : 0.6);
    final dist = (wide ? 62 : 46) + (wide ? 70 : 50) * t;
    final color = _confettiColors[i % _confettiColors.length];
    return Positioned(
      left: 115 + dist * math.cos(angle) - 5,
      top: 115 + dist * math.sin(angle) - 5,
      child: Opacity(
        opacity: (1 - t).clamp(0.0, 1.0),
        child: Container(
          width: 10 - (i % 3) * 2,
          height: 10 - (i % 3) * 2,
          decoration: BoxDecoration(
            color: color,
            shape: i.isEven ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: i.isEven ? null : BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

/// Draws the check stroke progressively (0..1).
class _CheckPainter extends CustomPainter {
  _CheckPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final path = Path()
      ..moveTo(size.width * 0.24, size.height * 0.53)
      ..lineTo(size.width * 0.44, size.height * 0.72)
      ..lineTo(size.width * 0.78, size.height * 0.30);
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final metrics = path.computeMetrics().toList();
    final total = metrics.fold<double>(0, (s, m) => s + m.length);
    var drawn = total * progress.clamp(0.0, 1.0);
    for (final m in metrics) {
      if (drawn <= 0) break;
      final len = math.min(drawn, m.length);
      canvas.drawPath(m.extractPath(0, len), paint);
      drawn -= len;
    }
  }

  @override
  bool shouldRepaint(covariant _CheckPainter old) => old.progress != progress;
}

/// Press-scale solid primary button with shine sweep.
class _ShineBtn extends StatefulWidget {
  const _ShineBtn({
    super.key,
    required this.label,
    required this.shine,
    required this.onTap,
  });

  final String label;
  final Animation<double> shine;
  final VoidCallback onTap;

  @override
  State<_ShineBtn> createState() => _ShineBtnState();
}

class _ShineBtnState extends State<_ShineBtn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      lowerBound: 0.96,
      upperBound: 1.0,
    )..value = 1.0;
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _press.value = 0.96,
      onTapUp: (_) => _press.value = 1.0,
      onTapCancel: () => _press.value = 1.0,
      onTap: () {
        _press.value = 1.0;
        widget.onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: ScaleTransition(
        scale: _press,
        child: AnimatedBuilder(
          animation: widget.shine,
          builder: (context, _) => Container(
            width: double.infinity,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: OxroColors.buttonBlue,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40051D47),
                  blurRadius: 12,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  widget.label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Transform.translate(
                      offset: Offset(-220 + 440 * widget.shine.value, 0),
                      child: Transform.rotate(
                        angle: 0.35,
                        child: Container(
                          width: 46,
                          color: Colors.white.withValues(
                            alpha: 0.30 * (1 - widget.shine.value),
                          ),
                        ),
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

/// Ambient bg for 16 (pairs with 17): peach glow + dot grid +
/// navy wave.
class _ResultBgPainter extends CustomPainter {
  _ResultBgPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..color = Colors.green.withValues(alpha: 0.08 + 0.02 * t);
    canvas.drawCircle(Offset(size.width * 0.5, 120), 150, glow);
    final dot = Paint()..color = OxroColors.royalBlue.withValues(alpha: 0.10);
    for (double x = 16; x < size.width; x += 26) {
      for (double y = 190; y < 300; y += 26) {
        canvas.drawCircle(Offset(x, y + 4 * t), 1.6, dot);
      }
    }
    final wave = Paint()..color = OxroColors.navyDark.withValues(alpha: 0.05);
    final path = Path()
      ..moveTo(0, size.height - 90)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height - 110 - 8 * t,
        size.width,
        size.height - 90,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, wave);
  }

  @override
  bool shouldRepaint(covariant _ResultBgPainter old) => old.t != t;
}

class _CustomTipDialog extends StatefulWidget {
  const _CustomTipDialog({required this.initial});

  /// Pre-filled amount in rupees; 0 starts empty.
  final int initial;

  @override
  State<_CustomTipDialog> createState() => _CustomTipDialogState();
}

class _CustomTipDialogState extends State<_CustomTipDialog> {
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
      setState(() => _error = 'Enter an amount between Rs 1 and Rs 2000');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const ValueKey('tip_custom_dialog'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: _ckSurface,
      title: const Text(
        'Add a tip',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: _ckInk,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '100% of your tip goes to the delivery partner.',
            style: TextStyle(fontSize: 12, color: _ckMuted),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('tip_custom_field'),
            controller: _controller,
            autofocus: true,
            cursorColor: _ckAccent,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            decoration: InputDecoration(
              prefixText: 'Rs',
              hintText: 'Enter amount',
              errorText: _error,
              filled: true,
              fillColor: _ckTint,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _ckLine),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _ckAccent, width: 1.5),
              ),
            ),
            onSubmitted: (_) => _apply(),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('tip_custom_clear'),
          style: TextButton.styleFrom(foregroundColor: _ckMuted),
          onPressed: () => Navigator.of(context).pop(0),
          child: const Text('No tip'),
        ),
        FilledButton(
          key: const ValueKey('tip_custom_apply'),
          style: FilledButton.styleFrom(
            backgroundColor: _ckAccent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: _apply,
          child: const Text('Add tip'),
        ),
      ],
    );
  }
}

class _GratitudeArt extends StatefulWidget {
  const _GratitudeArt();

  @override
  State<_GratitudeArt> createState() => _GratitudeArtState();
}

class _GratitudeArtState extends State<_GratitudeArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _idle;

  @override
  void initState() {
    super.initState();
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _idle.stop();
      _idle.value = 0;
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(context.rs(16));
    return Semantics(
      image: true,
      label: 'Delivery partner illustration',
      child: RepaintBoundary(
        child: SizedBox(
          key: const ValueKey('gratitude_art'),
          width: context.rs(56),
          height: context.rs(56),
          child: AnimatedBuilder(
            animation: _idle,
            builder: (context, child) {
              final wave = reduceMotion
                  ? 0.0
                  : math.sin(_idle.value * math.pi * 2);
              final glow = reduceMotion
                  ? 0.18
                  : 0.12 + 0.06 * (0.5 + 0.5 * wave);
              return Transform.translate(
                offset: Offset(0, -2.2 * wave),
                child: Transform.scale(
                  scale: 1.006 + 0.006 * wave,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      boxShadow: [
                        BoxShadow(
                          color: _ckAccent.withValues(alpha: glow),
                          blurRadius: 16,
                          spreadRadius: 1,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: child,
                  ),
                ),
              );
            },
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/checkout/delivery_partner.png',
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    filterQuality: FilterQuality.medium,
                  ),
                  if (!reduceMotion)
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: _SheenPainter(progress: _idle),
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
}

/// Soft diagonal light sweep, visible for a short slice of each idle loop.
class _SheenPainter extends CustomPainter {
  _SheenPainter({required this.progress}) : super(repaint: progress);

  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final phase = ((progress.value - 0.55) / 0.30).clamp(0.0, 1.0);
    if (phase <= 0 || phase >= 1) return;
    final alpha = math.sin(phase * math.pi) * 0.16;
    if (alpha <= 0.001) return;

    final transparent = Colors.white.withValues(alpha: 0);
    final highlight = Colors.white.withValues(alpha: alpha);
    final p = phase;
    final stops = <double>[
      0,
      (p - 0.18).clamp(0.0, 1.0),
      p,
      (p + 0.18).clamp(0.0, 1.0),
      1,
    ];
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [transparent, transparent, highlight, transparent, transparent],
        stops: stops,
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _SheenPainter oldDelegate) => false;
}

class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 1,
    width: double.infinity,
    child: CustomPaint(painter: _DashPainter()),
  );
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _ckLine.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(
        Offset(x, 0),
        Offset((x + 4).clamp(0.0, size.width).toDouble(), 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter oldDelegate) => false;
}
