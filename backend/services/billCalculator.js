'use strict';

const DELIVERY_SLABS = [
  [2, 2500],
  [3, 3300],
  [4, 4100],
  [5, 4900],
  [6, 5700],
  [7, 6500],
  [9, 7300],
];

function applyBps(paise, bps) {
  return Math.round((Number(paise) * Number(bps || 0)) / 10000);
}

function deliveryFeePaiseFor(distanceKm) {
  const km = Math.max(0, Number(distanceKm) || 0);
  for (const [maxKm, paise] of DELIVERY_SLABS) {
    if (km <= maxKm) return paise;
  }
  const [lastKm, lastPaise] = DELIVERY_SLABS[DELIVERY_SLABS.length - 1];
  return lastPaise + 800 * Math.ceil(km - lastKm);
}

function calculateBill({
  itemSubtotalPaise,
  distanceKm,
  paymentMethod,
  config = {},
  tipPaise = 0,
  discountPaise = 0,
  packagingPaise = 0,
  smallCartFeePaise = 0,
  restaurantFoodGstBps,
  overrides = {},
}) {
  const itemTotal = Math.max(0, Math.round(Number(itemSubtotalPaise) || 0));
  const cod = paymentMethod === 'cod';
  const foodGstBps = Number(
    restaurantFoodGstBps ?? config.foodGstBps ?? 500,
  );
  const deliveryGstBps = Number(config.deliveryGstBps ?? 500);
  const platformFee = Math.max(0, Math.round(Number(config.platformFeePaise) || 0));
  const codFee = cod
    ? Math.max(0, Math.round(Number(config.codFeePaise) || 0))
    : 0;

  const deliveryPartnerFee =
    overrides.deliveryFeePaise !== undefined
      ? Math.round(overrides.deliveryFeePaise)
      : deliveryFeePaiseFor(distanceKm);
  const foodGst = applyBps(itemTotal, foodGstBps);
  const deliveryGst = applyBps(deliveryPartnerFee, deliveryGstBps);
  const platformGst =
    overrides.platformGstPaise !== undefined
      ? Math.round(overrides.platformGstPaise)
      : Math.round(Number(config.platformGstPaise ?? applyBps(platformFee, 1800)));
  const payOnDeliveryFee = codFee;
  const payOnDeliveryGst = cod
    ? overrides.codGstPaise !== undefined
      ? Math.round(overrides.codGstPaise)
      : Math.round(Number(config.codGstPaise ?? applyBps(codFee, 1800)))
    : 0;

  const totalGst = foodGst + deliveryGst + platformGst + payOnDeliveryGst;
  const otherCharges =
    overrides.otherChargesPaise !== undefined
      ? Math.round(overrides.otherChargesPaise)
      : deliveryPartnerFee +
        platformFee +
        payOnDeliveryFee +
        Math.max(0, Math.round(packagingPaise)) +
        Math.max(0, Math.round(smallCartFeePaise)) +
        Math.max(0, Math.round(tipPaise)) -
        Math.max(0, Math.round(discountPaise));
  const grandTotal = itemTotal + otherCharges + totalGst;
  const cashRoundOff = (100 - (grandTotal % 100)) % 100;

  return {
    itemTotalPaise: itemTotal,
    foodGstPaise: foodGst,
    deliveryPartnerFeePaise: deliveryPartnerFee,
    deliveryGstPaise: deliveryGst,
    platformFeePaise: platformFee,
    platformGstPaise: platformGst,
    payOnDeliveryFeePaise: payOnDeliveryFee,
    payOnDeliveryGstPaise: payOnDeliveryGst,
    totalGstPaise: totalGst,
    otherChargesPaise: otherCharges,
    grandTotalPaise: grandTotal,
    cashRoundOffPaise: cashRoundOff,
    finalAmountPayablePaise: grandTotal + cashRoundOff,
    configVersion: Number(config.version || 1),
    distanceKm: Number(distanceKm) || 0,
    paymentMethod: cod ? 'cod' : String(paymentMethod || 'online'),
  };
}

function toLegacyBill(summary, { tipPaise = 0, discountPaise = 0 } = {}) {
  return {
    itemSubtotalPaise: summary.itemTotalPaise,
    packagingPaise: 0,
    deliveryPaise: summary.deliveryPartnerFeePaise,
    platformFeePaise: summary.platformFeePaise,
    smallCartFeePaise: 0,
    taxPaise: summary.totalGstPaise,
    tipPaise: Math.max(0, Math.round(tipPaise)),
    discountPaise: Math.max(0, Math.round(discountPaise)),
    grandTotalPaise: summary.grandTotalPaise,
    configVersion: summary.configVersion,
    donationPaise: 0,
  };
}

module.exports = {
  calculateBill,
  deliveryFeePaiseFor,
  toLegacyBill,
  applyBps,
  DELIVERY_SLABS,
};
