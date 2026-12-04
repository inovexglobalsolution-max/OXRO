/// Backend-calculated Bill Summary. The customer app only formats and
/// displays these values — all money maths lives in the backend.
class BillSummary {
  const BillSummary({
    required this.itemTotalPaise,
    required this.foodGstPaise,
    required this.deliveryPartnerFeePaise,
    required this.deliveryGstPaise,
    required this.platformFeePaise,
    required this.platformGstPaise,
    required this.payOnDeliveryFeePaise,
    required this.payOnDeliveryGstPaise,
    required this.totalGstPaise,
    required this.otherChargesPaise,
    required this.grandTotalPaise,
    required this.cashRoundOffPaise,
    required this.finalAmountPayablePaise,
    this.productDiscountPaise = 0,
    this.smallCartFeePaise = 0,
    this.packagingPaise = 0,
    this.foodGstBps = 0,
    this.deliveryGstBps = 0,
    this.platformGstBps = 0,
    this.payOnDeliveryGstBps = 0,
    this.configVersion = 1,
    this.distanceKm = 0,
    this.paymentMethod,
  });

  final int itemTotalPaise;
  final int foodGstPaise;
  final int deliveryPartnerFeePaise;
  final int deliveryGstPaise;
  final int platformFeePaise;
  final int platformGstPaise;
  final int payOnDeliveryFeePaise;
  final int payOnDeliveryGstPaise;
  final int totalGstPaise;
  final int productDiscountPaise;
  final int smallCartFeePaise;
  final int packagingPaise;
  final int otherChargesPaise;
  final int grandTotalPaise;
  final int cashRoundOffPaise;
  final int finalAmountPayablePaise;
  final int configVersion;
  final double distanceKm;
  final String? paymentMethod;
  final int foodGstBps;
  final int deliveryGstBps;
  final int platformGstBps;
  final int payOnDeliveryGstBps;

  bool get hasPayOnDelivery =>
      paymentMethod?.toLowerCase() == 'cod' ||
      payOnDeliveryFeePaise > 0 ||
      payOnDeliveryGstPaise > 0;

  static int _int(Map<String, dynamic> m, String key) =>
      (m[key] as num?)?.toInt() ?? 0;

  static BillSummary fromJson(Map<String, dynamic> m) => BillSummary(
    itemTotalPaise: _int(m, 'itemTotalPaise'),
    foodGstPaise: _int(m, 'foodGstPaise'),
    deliveryPartnerFeePaise: _int(m, 'deliveryPartnerFeePaise'),
    deliveryGstPaise: _int(m, 'deliveryGstPaise'),
    platformFeePaise: _int(m, 'platformFeePaise'),
    platformGstPaise: _int(m, 'platformGstPaise'),
    payOnDeliveryFeePaise: _int(m, 'payOnDeliveryFeePaise'),
    payOnDeliveryGstPaise: _int(m, 'payOnDeliveryGstPaise'),
    totalGstPaise: _int(m, 'totalGstPaise'),
    productDiscountPaise: _int(m, 'productDiscountPaise'),
    smallCartFeePaise: _int(m, 'smallCartFeePaise'),
    packagingPaise: _int(m, 'packagingPaise'),
    otherChargesPaise: _int(m, 'otherChargesPaise'),
    grandTotalPaise: _int(m, 'grandTotalPaise'),
    cashRoundOffPaise: _int(m, 'cashRoundOffPaise'),
    finalAmountPayablePaise: _int(m, 'finalAmountPayablePaise'),
    configVersion: _int(m, 'configVersion') == 0 ? 1 : _int(m, 'configVersion'),
    distanceKm: (m['distanceKm'] as num?)?.toDouble() ?? 0,
    foodGstBps: _int(m, 'foodGstBps'),
    deliveryGstBps: _int(m, 'deliveryGstBps'),
    platformGstBps: _int(m, 'platformGstBps'),
    payOnDeliveryGstBps: _int(m, 'payOnDeliveryGstBps'),
    paymentMethod: m['paymentMethod'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'itemTotalPaise': itemTotalPaise,
    'foodGstPaise': foodGstPaise,
    'deliveryPartnerFeePaise': deliveryPartnerFeePaise,
    'deliveryGstPaise': deliveryGstPaise,
    'platformFeePaise': platformFeePaise,
    'platformGstPaise': platformGstPaise,
    'payOnDeliveryFeePaise': payOnDeliveryFeePaise,
    'payOnDeliveryGstPaise': payOnDeliveryGstPaise,
    'totalGstPaise': totalGstPaise,
    'productDiscountPaise': productDiscountPaise,
    'smallCartFeePaise': smallCartFeePaise,
    'packagingPaise': packagingPaise,
    'otherChargesPaise': otherChargesPaise,
    'grandTotalPaise': grandTotalPaise,
    'cashRoundOffPaise': cashRoundOffPaise,
    'finalAmountPayablePaise': finalAmountPayablePaise,
    'configVersion': configVersion,
    'distanceKm': distanceKm,
    'foodGstBps': foodGstBps,
    'deliveryGstBps': deliveryGstBps,
    'platformGstBps': platformGstBps,
    'payOnDeliveryGstBps': payOnDeliveryGstBps,
    'paymentMethod': paymentMethod,
  };
}
