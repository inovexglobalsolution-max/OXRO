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

async function call(path, { headers = {} } = {}) {
  const res = await fetch(base + path, { headers });
  return { status: res.status, body: await res.json().catch(() => ({})) };
}

function auth() {
  return { Authorization: `Bearer ${token}` };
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

async function seed(orderId, overrides = {}) {
  await orderStore.create({
    id: orderId,
    customerId: 'cust-1',
    date: 'Today',
    createdAt: new Date().toISOString(),
    status: 'processing',
    products: [{ id: 'p1', name: 'Chicken Biryani', price: 180, qty: 2 }],
    restaurantName: 'Royal Kitchens',
    bill: { grandTotalPaise: 36000 },
    ...overrides,
  });
}

test('dashboard home reflects only this partner orders', async () => {
  await seed('O1');
  await seed('O2', { bill: { grandTotalPaise: 12000 } });
  await seed('OTHER', { restaurantName: 'Other Kitchen' });
  const res = await call('/partner/v1/dashboard/home', { headers: auth() });
  assert.equal(res.status, 200);
  assert.equal(res.body.stats.totalOrders, 2);
  assert.equal(res.body.stats.totalRevenue, 480);
  assert.equal(res.body.stats.weekdayLabels.length, 7);
  assert.equal(res.body.stats.weeklyRevenue.length, 7);
  assert.equal(res.body.topDishes[0].name, 'Chicken Biryani');
  assert.equal(res.body.topDishes[0].orders, 4);
});

test('analytics returns matching bars and labels for every range', async () => {
  await seed('O1');
  for (const [range, count] of [
    ['d7', 7],
    ['d30', 4],
    ['m1', 4],
    ['m3', 3],
  ]) {
    const res = await call(`/partner/v1/analytics?range=${range}`, {
      headers: auth(),
    });
    assert.equal(res.status, 200);
    assert.equal(res.body.bars.length, count);
    assert.equal(res.body.labels.length, count);
    assert.equal(res.body.totalOrders, 1);
    assert.equal(res.body.totalRevenue, 360);
  }
});

test('live order maps status to stage and amount', async () => {
  await seed('OXR1', { status: 'shipped', bill: { grandTotalPaise: 25000 } });
  const res = await call('/partner/v1/orders/live', { headers: auth() });
  assert.equal(res.status, 200);
  assert.equal(res.body.order.id, 'OXR1');
  assert.equal(res.body.order.stage, 1);
  assert.equal(res.body.order.amount, 250);
});

test('partner endpoints reject missing token', async () => {
  for (const path of [
    '/partner/v1/dashboard/home',
    '/partner/v1/analytics',
    '/partner/v1/orders/live',
  ]) {
    const res = await call(path);
    assert.equal(res.status, 401);
  }
});
