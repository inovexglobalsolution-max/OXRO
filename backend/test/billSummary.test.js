'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';

const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

const pricingStore = require('../services/pricingStore');
const { calculateBill, deliveryFeePaiseFor } = require('../services/billCalculator');

let server;
let base;

before(async () => {
  const app = require('../index');
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => new Promise((resolve) => server.close(resolve)));

const referenceConfig = {
  version: 1,
  platformFeePaise: 1439,
  platformGstPaise: 270,
  codFeePaise: 300,
  codGstPaise: 72,
  foodGstBps: 500,
  deliveryGstBps: 500,
};

function reference(overrides = {}) {
  return calculateBill({
    itemSubtotalPaise: 28000,
    distanceKm: 1.5,
    paymentMethod: 'cod',
    config: referenceConfig,
    overrides: { deliveryFeePaise: 2400, otherChargesPaise: 4299 },
    ...overrides,
  });
}

test('CASE 1 — reference order produces the exact provided values', () => {
  const b = reference();
  assert.equal(b.itemTotalPaise, 28000);
  assert.equal(b.foodGstPaise, 1400);
  assert.equal(b.deliveryPartnerFeePaise, 2400);
  assert.equal(b.deliveryGstPaise, 120);
  assert.equal(b.platformFeePaise, 1439);
  assert.equal(b.platformGstPaise, 270);
  assert.equal(b.payOnDeliveryFeePaise, 300);
  assert.equal(b.payOnDeliveryGstPaise, 72);
  assert.equal(b.totalGstPaise, 1862);
  assert.equal(b.otherChargesPaise, 4299);
  assert.equal(b.grandTotalPaise, 34161);
  assert.equal(b.cashRoundOffPaise, 39);
  assert.equal(b.finalAmountPayablePaise, 34200);
});

test('CASE 2 — food change only moves Food GST', () => {
  const b = calculateBill({
    itemSubtotalPaise: 30000,
    distanceKm: 1.5,
    paymentMethod: 'cod',
    config: referenceConfig,
  });
  assert.equal(b.foodGstPaise, 1500);
  assert.equal(b.deliveryPartnerFeePaise, 2500);
  assert.equal(b.deliveryGstPaise, 125);
  assert.equal(b.platformFeePaise, 1439);
  assert.equal(b.platformGstPaise, 270);
  assert.equal(b.payOnDeliveryFeePaise, 300);
  assert.equal(b.payOnDeliveryGstPaise, 72);
});

test('CASE 3 — distance slabs drive delivery fee + delivery GST only', () => {
  assert.equal(deliveryFeePaiseFor(1.5), 2500);
  assert.equal(deliveryFeePaiseFor(2.5), 3300);
  assert.equal(deliveryFeePaiseFor(3.5), 4100);
  assert.equal(deliveryFeePaiseFor(4.5), 4900);
  assert.equal(deliveryFeePaiseFor(5.5), 5700);
  assert.equal(deliveryFeePaiseFor(6.5), 6500);
  assert.equal(deliveryFeePaiseFor(8), 7300);
  assert.equal(deliveryFeePaiseFor(10), 8100);
  assert.equal(deliveryFeePaiseFor(11), 8900);

  const b = calculateBill({
    itemSubtotalPaise: 28000,
    distanceKm: 10,
    paymentMethod: 'cod',
    config: referenceConfig,
  });
  assert.equal(b.deliveryPartnerFeePaise, 8100);
  assert.equal(b.deliveryGstPaise, 405);
  assert.equal(b.foodGstPaise, 1400);
  assert.equal(b.platformFeePaise, 1439);
  assert.equal(b.payOnDeliveryFeePaise, 300);
});

test('CASE 4 + 5 — COD charges only for COD', () => {
  const cod = calculateBill({
    itemSubtotalPaise: 28000,
    distanceKm: 2.5,
    paymentMethod: 'cod',
    config: referenceConfig,
  });
  assert.equal(cod.payOnDeliveryFeePaise, 300);
  assert.equal(cod.payOnDeliveryGstPaise, 72);
  const online = calculateBill({
    itemSubtotalPaise: 28000,
    distanceKm: 2.5,
    paymentMethod: 'upi',
    config: referenceConfig,
  });
  assert.equal(online.payOnDeliveryFeePaise, 0);
  assert.equal(online.payOnDeliveryGstPaise, 0);
});

test('CASE 6 — restaurant food GST source can be supplied later', () => {
  const b = calculateBill({
    itemSubtotalPaise: 28000,
    distanceKm: 1.5,
    paymentMethod: 'upi',
    config: referenceConfig,
    restaurantFoodGstBps: 1200,
  });
  assert.equal(b.foodGstPaise, 3360);
  assert.equal(b.deliveryPartnerFeePaise, 2500);
});

test('POST /checkout/quote returns backend-calculated bill summary', async () => {
  pricingStore.resetForTests();
  const products = [{ id: 'p1', price: 280 }];
  const res = await fetch(`${base}/checkout/quote`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      products,
      distanceKm: 2.5,
      paymentMethod: 'upi',
      customerId: 'bill_test',
    }),
  });
  assert.equal(res.status, 200);
  const data = await res.json();
  const b = data.billSummary;
  assert.equal(b.itemTotalPaise, 28000);
  assert.equal(b.deliveryPartnerFeePaise, 3300);
  assert.equal(b.deliveryGstPaise, 165);
  assert.equal(b.foodGstPaise, 1400);
  assert.equal(b.payOnDeliveryFeePaise, 0);
  assert.equal(b.grandTotalPaise, b.itemTotalPaise + b.otherChargesPaise + b.totalGstPaise);
  assert.equal(b.finalAmountPayablePaise, b.grandTotalPaise + b.cashRoundOffPaise);
});
