'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.PAYU_KEY = 'testkey';
process.env.PAYU_SALT = 'testsalt';
process.env.PAYU_MODE = 'sandbox';
process.env.BASE_URL = 'https://oxro-backend.onrender.com';

const { test, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

const payu = require('../services/payu');
const upiAttemptStore = require('../services/upiAttemptStore');
const partnerNotificationStore = require('../services/partnerNotificationStore');
const orderStore = require('../services/orderStore');
const cartStore = require('../services/cartStore');
const pricingStore = require('../services/pricingStore');

let server;
let base;
let fetchCalls;

function jsonResponse(obj, status = 200) {
  return { ok: status >= 200 && status < 300, status, json: async () => obj, text: async () => JSON.stringify(obj) };
}

beforeEach(async () => {
  upiAttemptStore.resetForTests();
  partnerNotificationStore.resetForTests();
  orderStore.resetForTests();
  cartStore.resetForTests();
  pricingStore.resetForTests();
  fetchCalls = [];
  payu.setFetchForTests(async (url, opts = {}) => {
    fetchCalls.push({ url: String(url), opts });
    const u = String(url);
    if (u.includes('/_payment')) {
      return jsonResponse({ status: 1, result: { intentURIData: 'pa=merchant@payu&pn=OXRO&am=169.00&tr=tx1&cu=INR', referenceId: 'payu_ref_1' } });
    }
    if (u.includes('postservice')) {
      const body = String(opts.body || '');
      const m = /var1=([^&]+)/.exec(body);
      const txnid = m ? decodeURIComponent(m[1]) : 'unknown';
      const attempt = await upiAttemptStore.get(txnid);
      const amount = global.__PAYU_AMOUNT__ || ((attempt?.amount_paise || 16900) / 100).toFixed(2);
      return jsonResponse({
        status: 1,
        msg: '1 out of 1 Transactions Fetched Successfully',
        transaction_details: {
          [txnid]: { txnid, status: global.__PAYU_STATUS__ || 'success', amount, mihpayid: 'mih_123', bank_ref_num: 'bank_1' },
        },
      });
    }
    return jsonResponse({ error: 'unexpected' }, 404);
  });
  const app = require('../index');
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
  global.__PAYU_STATUS__ = 'success';
  global.__PAYU_AMOUNT__ = null;
});

afterEach(async () => {
  payu.setFetchForTests(null);
  await new Promise((resolve) => server.close(resolve));
});

async function post(path, body, headers = {}) {
  const res = await fetch(base + path, { method: 'POST', headers: { 'Content-Type': 'application/json', ...headers }, body: JSON.stringify(body) });
  const data = await res.json().catch(() => ({}));
  return { status: res.status, data, headers: res.headers };
}
async function get(path, headers = {}) {
  const res = await fetch(base + path, { headers });
  const data = await res.json().catch(() => ({}));
  return { status: res.status, data };
}

function baseBody() {
  return {
    customerId: 'cust_1',
    products: [{ id: 'p1', name: 'A', price: 169, qty: 1 }],
    distanceKm: 1,
    paymentMethod: 'upi',
    upiApp: 'gpay',
    restaurantId: 'R1',
    restaurantName: 'R One',
    firstname: 'Sachin',
    email: 's@example.com',
    phone: '9876543210',
  };
}

test('UPI create returns intent uri and does not create order', async () => {
  const q = await post('/checkout/quote', { ...baseBody(), paymentMethod: 'upi' });
  assert.equal(q.status, 200);
  const res = await post('/checkout/upi/create', baseBody());
  assert.equal(res.status, 201, JSON.stringify(res.data));
  assert.equal(res.data.provider, 'payu');
  assert.ok(res.data.txnid);
  assert.ok(String(res.data.intentUriData).includes('pa='));
  assert.equal((await orderStore.listByCustomer('cust_1')).length, 0);
});

test('UPI status confirms only after verified provider success and creates paid order once', async () => {
  const created = await post('/checkout/upi/create', baseBody());
  assert.equal(created.status, 201);
  const txnid = created.data.txnid;
  const s1 = await get(`/checkout/upi/status/${encodeURIComponent(txnid)}?customerId=cust_1`);
  assert.equal(s1.status, 200);
  assert.equal(s1.data.status, 'success');
  assert.ok(s1.data.orderId);
  const orders = await orderStore.listByCustomer('cust_1');
  assert.equal(orders.length, 1);
  assert.equal(orders[0].paymentStatus, 'paid');
  assert.equal(orders[0].paymentMethod, 'upi');

  // poll again - no duplicate order
  const s2 = await get(`/checkout/upi/status/${encodeURIComponent(txnid)}?customerId=cust_1`);
  assert.equal(s2.data.status, 'success');
  assert.equal((await orderStore.listByCustomer('cust_1')).length, 1);
});

test('UPI pending does not create order', async () => {
  global.__PAYU_STATUS__ = 'pending';
  const created = await post('/checkout/upi/create', baseBody());
  const s = await get(`/checkout/upi/status/${created.data.txnid}?customerId=cust_1`);
  assert.equal(s.data.status, 'pending');
  assert.equal((await orderStore.listByCustomer('cust_1')).length, 0);
});

test('UPI failed does not create order', async () => {
  global.__PAYU_STATUS__ = 'failure';
  const created = await post('/checkout/upi/create', baseBody());
  const s = await get(`/checkout/upi/status/${created.data.txnid}?customerId=cust_1`);
  assert.equal(s.data.status, 'failed');
  assert.equal((await orderStore.listByCustomer('cust_1')).length, 0);
});

test('invalid/missing webhook hash does not confirm without verified API success', async () => {
  global.__PAYU_STATUS__ = 'pending';
  const created = await post('/checkout/upi/create', baseBody());
  const txnid = created.data.txnid;
  const res = await fetch(base + '/checkout/upi/webhook', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ txnid, status: 'success', amount: '169.00', hash: 'bad' }).toString(),
  });
  assert.equal(res.status, 200);
  assert.equal((await orderStore.listByCustomer('cust_1')).length, 0);
  const attempt = await upiAttemptStore.get(txnid);
  assert.notEqual(attempt.status, 'success');
});

test('amount mismatch from provider never confirms order', async () => {
  const created = await post('/checkout/upi/create', baseBody());
  global.__PAYU_AMOUNT__ = '1.00';
  const s = await get(`/checkout/upi/status/${created.data.txnid}?customerId=cust_1`);
  assert.notEqual(s.data.status, 'success');
  assert.equal((await orderStore.listByCustomer('cust_1')).length, 0);
});

test('partner notification emitted once on verified success', async () => {
  const created = await post('/checkout/upi/create', baseBody());
  await get(`/checkout/upi/status/${created.data.txnid}?customerId=cust_1`);
  await get(`/checkout/upi/status/${created.data.txnid}?customerId=cust_1`);
  const notes = await partnerNotificationStore.listByRestaurant('R1');
  assert.equal(notes.length, 1);
  assert.equal(notes[0].kind, 'order_paid_upi');
});

test('client cannot confirm by calling status without provider success', async () => {
  global.__PAYU_STATUS__ = 'pending';
  const created = await post('/checkout/upi/create', baseBody());
  await get(`/checkout/upi/status/${created.data.txnid}?customerId=cust_1`);
  assert.equal((await orderStore.listByCustomer('cust_1')).length, 0);
});
