import 'package:flutter/foundation.dart';
import 'package:oxro_pricing/oxro_pricing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oxro/features/cart/data/cart_store.dart';
import 'package:oxro/features/checkout/data/saved_card.dart';
import 'package:oxro/features/coupons/data/coupon_store.dart';
import 'package:oxro/features/premium/data/premium_store.dart';
import 'package:oxro/features/pricing/data/pricing_config_store.dart';

/// Payment method for 15 Checkout.
enum PaymentMethod { upi, card, wallet, cod }

const paymentLabels = {
  PaymentMethod.upi: 'UPI',
  PaymentMethod.card: 'Card',
  PaymentMethod.wallet: 'Wallet',
  PaymentMethod.cod: 'COD',
};

const paymentSubs = {
  PaymentMethod.upi: 'GooglePay / PhonePe',
  PaymentMethod.card: 'Visa / Mastercard / RuPay',
  PaymentMethod.wallet: 'OXRO Balance',
  PaymentMethod.cod: 'Cash on Delivery',
};

/// Checkout state (mock, in-memory).
///
/// The bill is computed by [PricingEngine] from [PricingConfigStore] so the
/// platform fee, taxes, delivery and tip all come from one versioned source.
/// Totals: items + delivery + platform fee + GST + tip − coupon + donation.
class PaymentStore extends ChangeNotifier {
  PaymentStore._();

  /// Global instance (tests call [resetForTests] in setUp).
  static final PaymentStore instance = PaymentStore._();

  @visibleForTesting
  static void resetForTests() {
    instance._method = PaymentMethod.upi;
    instance._paymentLabel = paymentLabels[PaymentMethod.upi]!;
    instance._upiApp = null;
    instance._coupon = '';
    instance._tipPaise = 0;
    instance._donationPaise = 0;
    instance._codCashAmount = null;
    instance._codChangePreference = null;
    instance._codTxnId = null;
    instance._codWalletCreditPaise = 0;
    instance._codConsentAmountPaise = 0;
    instance._codConsentCartRevision = -1;
    instance._savedCards = <SavedCard>[];
    instance._selectedCard = null;
    PricingConfigStore.instance.resetToInitial();
    instance.notifyListeners();
  }

  PaymentMethod _method = PaymentMethod.upi;
  String _paymentLabel = paymentLabels[PaymentMethod.upi]!;
  List<SavedCard> _savedCards = <SavedCard>[];
  SavedCard? _selectedCard;

  /// Which UPI app the customer picked for the direct intent path
  /// ('gpay' | 'phonepe' | 'paytm' | 'whatsapp' | 'any'), or null when the
  /// selection has no direct-intent target (cards, COD, UPI-ID, etc.).
  String? _upiApp;

  /// Applied coupon code only — discount/shipping are recomputed live
  /// from the current cart so shrinking the bag auto-invalidates
  /// stale savings (no money-loss window).
  /// The code itself is persisted; savings always re-derive.
  String _coupon = '';

  /// Customer tip in paise (100% passed to the delivery partner).
  int _tipPaise = 0;

  /// OXRO Foundation donation in paise — kept separate from the
  /// delivery partner tip; rides on top of the quote everywhere.
  int _donationPaise = 0;

  /// Smart Change: cash amount entered by customer for COD (rupees).
  double? _codCashAmount;

  /// Smart Change: preference for extra cash ('wallet' or 'physical').
  String? _codChangePreference;

  /// Smart Change: server transaction id after successful activation.
  String? _codTxnId;

  /// Smart Change: confirmed wallet credit for the consent (paise).
  int _codWalletCreditPaise = 0;

  /// Smart Change: order amount (paise) the consent was granted against.
  int _codConsentAmountPaise = 0;

  /// Cart revision the COD consent was granted for (stale after cart change).
  int _codConsentCartRevision = -1;

  static const _kCoupon = 'oxro_coupon_v1';

  /// Loads persisted coupon code (call once at splash).
  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final code = p.getString(_kCoupon) ?? '';
      if (code.isEmpty) return;
      if (CouponStore.byCode(code) == null) return;
      _coupon = code;
      notifyListeners();
    } catch (_) {
      // Best-effort cache only.
    }
  }

  Future<void> _persistCoupon() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (_coupon.isEmpty) {
        await p.remove(_kCoupon);
      } else {
        await p.setString(_kCoupon, _coupon);
      }
    } catch (_) {
      // Best-effort cache only.
    }
  }

  /// Delivery fee charged to the customer (rupees).
  static int get shippingFee =>
      PricingConfigStore.instance.config.customerDeliveryFeePaise ~/ 100;

  PaymentMethod get method => _method;
  String get coupon => _coupon;
  int get tipPaise => _tipPaise;
  int get donationPaise => _donationPaise;

  /// The selected UPI app for the direct-intent path, or null.
  String? get upiApp => _upiApp;

  List<SavedCard> get savedCards => List.unmodifiable(_savedCards);
  SavedCard? get selectedCard => _selectedCard;

  void setSavedCards(List<SavedCard> cards) {
    _savedCards = List<SavedCard>.from(cards);
    if (_selectedCard != null) {
      final match = _savedCards.where((c) => c.id == _selectedCard!.id);
      _selectedCard = match.isEmpty ? null : match.first;
    }
    _selectedCard ??= _savedCards
        .where((c) => c.isDefault)
        .cast<SavedCard?>()
        .firstWhere(
          (c) => c != null,
          orElse: () => _savedCards.isEmpty ? null : _savedCards.first,
        );
    if (_selectedCard == null && _method == PaymentMethod.card) {
      _paymentLabel = paymentLabels[PaymentMethod.card]!;
    }
    notifyListeners();
  }

  void addSavedCard(SavedCard card) {
    _savedCards = [card, ..._savedCards.where((c) => c.id != card.id)];
    if (card.isDefault) {
      _savedCards = _savedCards
          .map((c) => c.copyWith(isDefault: c.id == card.id))
          .toList();
    }
    if (_method == PaymentMethod.card || _selectedCard == null) {
      _selectedCard = _savedCards.firstWhere(
        (c) => c.id == card.id,
        orElse: () => card,
      );
    }
    notifyListeners();
  }

  void removeSavedCard(String cardId) {
    final removedSelected = _selectedCard?.id == cardId;
    _savedCards = _savedCards.where((c) => c.id != cardId).toList();
    if (removedSelected) {
      SavedCard? next;
      for (final c in _savedCards) {
        if (c.isDefault) {
          next = c;
          break;
        }
      }
      next ??= _savedCards.isEmpty ? null : _savedCards.first;
      _selectedCard = next;
      if (_method == PaymentMethod.card && _selectedCard == null) {
        _paymentLabel = paymentLabels[PaymentMethod.card]!;
      }
    }
    notifyListeners();
  }

  void setDefaultSavedCard(String cardId) {
    _savedCards = _savedCards
        .map((c) => c.copyWith(isDefault: c.id == cardId))
        .toList();
    for (final c in _savedCards) {
      if (c.id == cardId) {
        _selectedCard = c;
        break;
      }
    }
    notifyListeners();
  }

  /// Foundation donation in rupees.
  int get donation => _donationPaise ~/ 100;

  /// Smart Change: cash amount entered by customer for COD (rupees).
  double? get codCashAmount => _codCashAmount;

  /// Smart Change: preference for extra cash ('wallet' or 'physical').
  String? get codChangePreference => _codChangePreference;

  /// Smart Change: server txn id (non-null = consent activated).
  String? get codTxnId => _codTxnId;

  /// Smart Change: confirmed wallet credit (paise).
  int get codWalletCreditPaise => _codWalletCreditPaise;

  /// Smart Change: order amount the consent was granted for (paise).
  int get codConsentAmountPaise => _codConsentAmountPaise;

  /// Cart revision the COD consent was granted for.
  int get codConsentCartRevision => _codConsentCartRevision;

  /// True once Smart Change consent is activated for the current COD flow.
  bool get hasCodSmartChange =>
      _codTxnId != null && _codCashAmount != null && _codCashAmount! > 0;

  /// COD consent is valid only for the same cart revision and payable amount.
  bool isCodConsentValidFor({
    required int toPayPaise,
    required int cartRevision,
  }) {
    return hasCodSmartChange &&
        _codConsentAmountPaise == toPayPaise &&
        _codConsentCartRevision == cartRevision;
  }

  Coupon? get _applied => _coupon.isEmpty ? null : CouponStore.byCode(_coupon);

  /// Live discount for the current cart (0 when below minOrder).
  int get discount => _applied?.discountFor(itemsTotal) ?? 0;

  /// Live free-shipping (valid only while cart meets minOrder).
  bool get freeShip {
    final k = _applied;
    if (k == null || !k.freeShip) return false;
    return itemsTotal >= k.minOrder;
  }

  /// PREMIUM members get free delivery above the membership threshold.
  bool get premiumFreeDelivery =>
      PremiumStore.instance.isMember &&
      itemsTotal > PremiumStore.freeDeliveryMinOrder;

  /// Delivery fee after FREESHIP or the PREMIUM benefit (rupees).
  int get deliveryFee =>
      (itemsTotal > 199 || freeShip || premiumFreeDelivery) ? 0 : shippingFee;

  /// Customer platform fee in rupees (₹0 during a promo).
  int get platformFee =>
      PricingConfigStore.instance.effectivePlatformFeePaise ~/ 100;

  /// Tip in rupees.
  int get tip => _tipPaise ~/ 100;

  void setTipPaise(int paise) {
    final v = paise < 0 ? 0 : paise;
    if (v == _tipPaise) return;
    _tipPaise = v;
    notifyListeners();
  }

  void setDonationPaise(int paise) {
    final v = paise < 0 ? 0 : paise;
    if (v == _donationPaise) return;
    _donationPaise = v;
    notifyListeners();
  }

  void setCodCashAmount(double? amount) {
    if (amount == _codCashAmount) return;
    _codCashAmount = amount;
    notifyListeners();
  }

  void setCodChangePreference(String? preference) {
    if (preference == _codChangePreference) return;
    _codChangePreference = preference;
    notifyListeners();
  }

  /// Saves a successfully activated Smart Change consent (server-confirmed).
  void setCodSmartChange({
    required String txnId,
    required double cashAmount,
    required int walletCreditPaise,
    required int consentAmountPaise,
    int? cartRevision,
  }) {
    _codTxnId = txnId;
    _codCashAmount = cashAmount;
    _codWalletCreditPaise = walletCreditPaise;
    _codConsentAmountPaise = consentAmountPaise;
    _codConsentCartRevision = cartRevision ?? _codConsentCartRevision;
    _codChangePreference = 'wallet';
    notifyListeners();
  }

  void clearCodSmartChange() {
    if (_codCashAmount == null &&
        _codChangePreference == null &&
        _codTxnId == null &&
        _codConsentCartRevision == -1) {
      return;
    }
    _codCashAmount = null;
    _codChangePreference = null;
    _codTxnId = null;
    _codWalletCreditPaise = 0;
    _codConsentAmountPaise = 0;
    _codConsentCartRevision = -1;
    notifyListeners();
  }

  void select(
    PaymentMethod m, {
    String? label,
    String? upiApp,
    SavedCard? card,
  }) {
    _method = m;
    _upiApp = m == PaymentMethod.upi ? upiApp : null;
    _selectedCard = m == PaymentMethod.card ? card : null;
    if (label != null) {
      _paymentLabel = label;
    } else if (card != null) {
      _paymentLabel = card.displayLabel;
    } else {
      _paymentLabel = paymentLabels[m] ?? _paymentLabel;
    }
    if (m != PaymentMethod.cod) {
      _codCashAmount = null;
      _codChangePreference = null;
      _codTxnId = null;
      _codWalletCreditPaise = 0;
      _codConsentAmountPaise = 0;
      _codConsentCartRevision = -1;
    }
    notifyListeners();
  }

  String get paymentLabel {
    final label = _paymentLabel;
    if (label.isNotEmpty) return label;
    return paymentLabels[_method] ?? 'Payment';
  }

  /// Returns true when code accepted for current cart total.
  /// Unknown codes and below-minimum carts are rejected.
  bool applyCoupon(String code) {
    final k = CouponStore.byCode(code);
    if (k == null) return false;
    final off = k.discountFor(itemsTotal);
    if (itemsTotal < k.minOrder || (off <= 0 && !k.freeShip)) {
      return false;
    }
    _coupon = k.code;
    notifyListeners();
    _persistCoupon();
    return true;
  }

  void clearCoupon() {
    if (_coupon.isEmpty) return;
    _coupon = '';
    notifyListeners();
    _persistCoupon();
  }

  int get itemsTotal => CartStore.instance.totalPrice;

  int get itemsCount => CartStore.instance.count;

  /// Builds the bill for an explicit cart subtotal. Callers that already
  /// hold the live [CartStore] total pass it here so the quote can never be
  /// rebuilt from an empty/stale cart.
  OrderQuote quoteForItemsTotal(int itemsTotalRupees) {
    final total = itemsTotalRupees < 0 ? 0 : itemsTotalRupees;
    final cfg = PricingConfigStore.instance.config;
    final taxCfg = cfg.copyWith(customerGstBps: 0);
    final discountPaise = discount * 100;
    final sub = SubOrderInput(
      restaurantId: 'oxro',
      foodSubtotalPaise: total * 100,
      packagingPaise: cfg.customerPackagingFeePaise,
      deliveryFeePaise: deliveryFee * 100,
      oxroDiscountPaise: discountPaise,
      tipPaise: _tipPaise,
    );
    final platformFee = PricingConfigStore.instance.effectivePlatformFeePaise;
    final quote = PricingEngine(taxCfg).quoteOrder(
      OrderQuoteInput(subOrders: [sub], platformFeeOverridePaise: platformFee),
    );
    if (total == 0 || quote.grandTotalPaise > 0 || discountPaise > 0) {
      return quote;
    }
    final itemSubtotal = total * 100;
    final smallCartFee = PricingEngine.smallCartFeePaiseFor(itemSubtotal);
    final tax = 0; // GST included in dish prices
    return OrderQuote(
      itemSubtotalPaise: itemSubtotal,
      packagingPaise: cfg.customerPackagingFeePaise,
      deliveryFeePaise: deliveryFee * 100,
      platformFeePaise: platformFee,
      smallCartFeePaise: smallCartFee,
      taxPaise: tax,
      tipPaise: _tipPaise,
      discountPaise: 0,
      grandTotalPaise:
          itemSubtotal +
          cfg.customerPackagingFeePaise +
          deliveryFee * 100 +
          platformFee +
          smallCartFee +
          tax +
          _tipPaise,
      subOrders: quote.subOrders,
      configVersion: cfg.version,
    );
  }

  /// The engine bill for the current cart. Single restaurant today; the
  /// food-conversion phase groups this per restaurant for split orders.
  OrderQuote get quote => quoteForItemsTotal(itemsTotal);

  int get toPay => (quote.grandTotalPaise + _donationPaise) ~/ 100;

  /// Exact grand total in paise (for invoices/tests).
  int get toPayPaise => quote.grandTotalPaise + _donationPaise;
}
