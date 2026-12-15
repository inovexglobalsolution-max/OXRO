'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.SUPABASE_PUBLISHABLE_KEY = '';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'test-secret';

const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const jwt = require('jsonwebtoken');

const partnerStore = require('../services/partnerStore');
const orderStore = require('../services/orderStore');

let server;
let base;
let token;

async function call(path, { method = 'GET', body, auth = true } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  if (auth) headers.Authorization = `Bearer ${token}`;
  const res = await fetch(base + path, {
    method,
    headers,
    body: body == null ? undefined : JSON.stringify(body),
  });
  return {
    status: res.status,
    body: await res.json().catch(() => ({})),
  };
}

before(async () => {
  const app = require('../index');
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => new Promise((resolve) => server.close(resolve)));

beforeEach(async () => {
  partnerStore.resetForTests();
  orderStore.resetForTests();
  const partner = await partnerStore.create({
    name: 'Ravi Sharma',
    email: 'ravi@royalkitchens.in',
    restaurantName: 'Royal Kitchens',
    phone: '9876543210',
    city: 'Chennai',
  });
  token = jwt.sign(
    { sub: partner.id, email: partner.email, role: 'partner' },
    process.env.JWT_SECRET,
  );
});

async function seed(id, overrides = {}) {
  await orderStore.create({
    id,
    customerId: 'cust-1',
    date: 'Today',
    createdAt: new Date().toISOString(),
    status: 'processing',
    products: [{ id: 'p1', name: 'Chicken Biryani', price: 180, qty: 2 }],
    restaurantName: 'Royal Kitchens',
    deliveryAddressSnapshot: { name: 'Ravi Kumar', phone: '9840123456' },
    bill: { grandTotalPaise: 36000 },
    ...overrides,
  });
}

test('partner lists only their own orders with mapped customer fields', async () => {
  await seed('O1');
  await seed('OTHER', { restaurantName: 'Some Other Kitchen' });
  const res = await call('/partner/v1/orders');
  assert.equal(res.status, 200);
  assert.equal(res.body.orders.length, 1);
  assert.equal(res.body.orders[0].id, 'O1');
  assert.equal(res.body.orders[0].customerName, 'Ravi Kumar');
  assert.equal(res.body.orders[0].customerPhone, '9840123456');
});

test('accept and reject move a new order to shipped or cancelled', async () => {
  await seed('O1');
  const accepted = await call('/partner/v1/orders/O1/accept', { method: 'POST' });
  assert.equal(accepted.status, 200);
  assert.equal(accepted.body.order.status, 'shipped');
  const again = await call('/partner/v1/orders/O1/accept', { method: 'POST' });
  assert.equal(again.status, 409);

  await seed('O2');
  const rejected = await call('/partner/v1/orders/O2/reject', { method: 'POST' });
  assert.equal(rejected.status, 200);
  assert.equal(rejected.body.order.status, 'cancelled');
});

test('stage updates follow the order lifecycle', async () => {
  await seed('O1');
  for (const [stage, expected] of [
    [1, 'shipped'],
    [2, 'outForDelivery'],
    [3, 'delivered'],
  ]) {
    const res = await call('/partner/v1/orders/O1/stage', {
      method: 'POST',
      body: { stage },
    });
    assert.equal(res.status, 200);
    assert.equal(res.body.order.status, expected);
  }
  const invalid = await call('/partner/v1/orders/O1/stage', {
    method: 'POST',
    body: { stage: 1 },
  });
  assert.equal(invalid.status, 409);
});

test('orders endpoints reject missing token and isolate other partners', async () => {
  await seed('O1');
  const missing = await call('/partner/v1/orders', { auth: false });
  assert.equal(missing.status, 401);

  const other = await partnerStore.create({
    name: 'Other Owner',
    email: 'other@example.com',
    restaurantName: 'Other Kitchen',
    phone: '9876543210',
    city: 'Chennai',
  });
  const foreign = jwt.sign(
    { sub: other.id, email: other.email, role: 'partner' },
    process.env.JWT_SECRET,
  );
  const list = await fetch(`${base}/partner/v1/orders`, {
    headers: { Authorization: `Bearer ${foreign}` },
  });
  assert.equal(list.status, 200);
  assert.equal((await list.json()).orders.length, 0);

  const detail = await fetch(`${base}/partner/v1/orders/O1`, {
    headers: { Authorization: `Bearer ${foreign}` },
  });
  assert.equal(detail.status, 404);
});

test('order detail returns 404 for an unknown id', async () => {
  const res = await call('/partner/v1/orders/ghost');
  assert.equal(res.status, 404);
});
