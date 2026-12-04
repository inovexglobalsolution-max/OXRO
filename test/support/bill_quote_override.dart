import 'package:oxro/app/repositories/order_repo.dart';
import 'package:oxro/features/orders/data/bill_summary.dart';

const testBillQuote = BillSummary(
  itemTotalPaise: 28000,
  foodGstPaise: 1400,
  deliveryPartnerFeePaise: 3300,
  deliveryGstPaise: 165,
  platformFeePaise: 1439,
  platformGstPaise: 270,
  payOnDeliveryFeePaise: 300,
  payOnDeliveryGstPaise: 72,
  totalGstPaise: 1907,
  otherChargesPaise: 5039,
  grandTotalPaise: 34946,
  cashRoundOffPaise: 54,
  finalAmountPayablePaise: 35000,
  paymentMethod: 'cod',
  distanceKm: 2.4,
);

void installTestBillQuote() {
  OrderRepo.debugQuoteOverride = testBillQuote;
  OrderRepo.lastQuoteError = null;
}

void clearTestBillQuote() {
  OrderRepo.debugQuoteOverride = null;
  OrderRepo.lastQuoteError = null;
}
