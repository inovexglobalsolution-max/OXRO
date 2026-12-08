'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.RAZORPAY_KEY_ID = 'rzp_test_key';
process.env.RAZORPAY_KEY_SECRET = 'secret';

const { test, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

const razorpay = require('../services/razorpay');
const paymentAttemptStore = require('../services/paymentAttemptStore');
const pricingStore = require('../services/pricingStore');

let server;
let base;
let originalCreateOrder;

beforeEach(async () => {
  paymentAttemptStore.resetForTests();
  pricingStore.resetForTests();
  originalCreateOrder = razorpay.createOrder;
  const app = require('../index');
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

afterEach(async () => {
  razorpay.createOrder = originalCreateOrder;
  await new Promise((resolve) => server.close(resolve));
});

async function post(path, body) {
  const res = await fetch(base + path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  const data = await res.json().catch(() => ({}));
  return { status: res.status, data };
}

function quoteBody(amountPaise) {
  return {
    amountPaise,
    orderId: 'OXRO_TEST_1',
    products: [{ id: 'p1', name: 'A', price: 900, qty: 1 }],
    distanceKm: 1,
    paymentMethod: 'card',
    tipPaise: 0,
    discountPaise: 0,
    donationPaise: 0,
    restaurantFoodGstBps: 0,
    packagingPaise: 0,
  };
}

test('createRazorpayOrder uses server-calculated amount and preserves paise', async () => {
  let seen;
  razorpay.createOrder = async (payload) => {
    seen = payload;
    return { ok: true, data: { id: 'order_1', amount: payload.amountPaise, currency: 'INR' } };
  };

  const cases = [
    { amountPaise: 100, price: 1 },
    { amountPaise: 10000, price: 100 },
    { amountPaise: 50000, price: 500 },
    { amountPaise: 96300, price: 963 },
    { amountPaise: 125000, price: 1250 },
  ];

  for (const c of cases) {
    seen = null;
    const body = quoteBody(c.amountPaise);
    body.products = [{ id: 'p1', name: 'A', price: c.price, qty: 1 }];
    // Use quote endpoint to get authoritative expected paise for this cart.
    const q = await post('/checkout/quote', body);
    assert.equal(q.status, 200);
    body.amountPaise = q.data.billSummary.finalAmountPayablePaise;

    const res = await post('/checkout/razorpay-order', body);
    assert.equal(res.status, 201, JSON.stringify(res.data));
    assert.equal(res.data.amount, body.amountPaise);
    assert.equal(seen.amountPaise, body.amountPaise);
  }
});

test('createRazorpayOrder rejects mismatched client amount', async () => {
  let called = false;
  razorpay.createOrder = async () => {
    called = true;
    return { ok: true, data: { id: 'order_x', amount: 100, currency: 'INR' } };
  };

  const body = quoteBody(96300);
  body.amountPaise = 100; // tampered
  const res = await post('/checkout/razorpay-order', body);
  assert.equal(res.status, 400);
  assert.equal(res.data.code, 'amount_mismatch');
  assert.equal(called, false);
});
