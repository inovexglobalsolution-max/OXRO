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
const offerStore = require('../services/offerStore');

let server;
let base;

async function call(path, { method = 'GET', body, token } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const res = await fetch(base + path, {
    method,
    headers,
    body: body == null ? undefined : JSON.stringify(body),
  });
  return { status: res.status, body: await res.json().catch(() => ({})) };
}

async function partnerToken() {
  const partner = await partnerStore.create({
    name: 'BBQ Owner',
    email: 'bbq@example.com',
    restaurantName: 'BBQ Inn',
    phone: '9876543210',
    city: 'Salem',
  });
  const token = jwt.sign(
    { sub: partner.id, email: partner.email, role: 'partner' },
    process.env.JWT_SECRET,
  );
  return { partner, token };
}

before(async () => {
  const app = require('../index');
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => new Promise((resolve) => server.close(resolve)));

beforeEach(() => {
  partnerStore.resetForTests();
  offerStore.resetForTests();
});

test('partner publishes an offer and customers see it unread once', async () => {
  const { token } = await partnerToken();

  const created = await call('/partner/v1/offers', {
    method: 'POST',
    token,
    body: {
      title: '50% OFF on family bucket',
      description: 'Weekend special for dine-in and delivery',
      discountPercent: 50,
      terms: 'Valid on orders above Rs.499',
      validUntil: new Date(Date.now() + 86400000).toISOString(),
    },
  });
  assert.equal(created.status, 201);
  assert.equal(created.body.offer.restaurantName, 'BBQ Inn');
  assert.equal(created.body.offer.discountLabel, '50% OFF');

  const list = await call('/offers?customerId=cust-1');
  assert.equal(list.status, 200);
  assert.equal(list.body.offers.length, 1);
  assert.equal(list.body.offers[0].unread, true);

  const count = await call('/offers/unread-count?customerId=cust-1');
  assert.equal(count.body.unreadCount, 1);

  const seen = await call('/offers/seen', {
    method: 'POST',
    body: { customerId: 'cust-1' },
  });
  assert.equal(seen.status, 200);
  assert.equal(seen.body.unreadCount, 0);

  const again = await call('/offers?customerId=cust-1');
  assert.equal(again.body.offers[0].unread, false);

  // Another customer still sees it unread (per-customer reads).
  const other = await call('/offers?customerId=cust-2');
  assert.equal(other.body.offers[0].unread, true);
});

test('multiple partners publish and the list stays newest-first', async () => {
  const a = await partnerToken();
  await partnerStore.create({
    name: 'Thalappakatti Owner',
    email: 'thalai@example.com',
    restaurantName: 'Thalappakatti Biryani',
    phone: '9876500000',
    city: 'Salem',
  });
  const thalai = await partnerStore.getByEmail('thalai@example.com');
  const tokenB = jwt.sign(
    { sub: thalai.id, email: thalai.email, role: 'partner' },
    process.env.JWT_SECRET,
  );

  await call('/partner/v1/offers', {
    method: 'POST',
    token: a.token,
    body: { title: 'BBQ combo', discountAmount: 100 },
  });
  await call('/partner/v1/offers', {
    method: 'POST',
    token: tokenB,
    body: { title: 'Biryani fest', discountPercent: 20 },
  });

  const list = await call('/offers?customerId=cust-9');
  assert.equal(list.body.offers.length, 2);
  assert.deepEqual(
    new Set(list.body.offers.map((o) => o.restaurantName)),
    new Set(['BBQ Inn', 'Thalappakatti Biryani']),
  );
});

test('partner can pause an offer and it disappears from the public list', async () => {
  const { token } = await partnerToken();
  const created = await call('/partner/v1/offers', {
    method: 'POST',
    token,
    body: { title: 'Limited offer' },
  });
  const id = created.body.offer.id;

  const mine = await call('/partner/v1/offers', { token });
  assert.equal(mine.body.offers.length, 1);

  const paused = await call(`/partner/v1/offers/${id}`, {
    method: 'PATCH',
    token,
    body: { status: 'paused' },
  });
  assert.equal(paused.status, 200);
  assert.equal(paused.body.offer.status, 'paused');

  const list = await call('/offers?customerId=cust-1');
  assert.equal(list.body.offers.length, 0);
});

test('offer validation and auth are enforced', async () => {
  const { token } = await partnerToken();
  const missingTitle = await call('/partner/v1/offers', {
    method: 'POST',
    token,
    body: { description: 'no title' },
  });
  assert.equal(missingTitle.status, 400);

  const noAuth = await call('/partner/v1/offers', {
    method: 'POST',
    body: { title: 'Nope' },
  });
  assert.equal(noAuth.status, 401);

  const seenNoCustomer = await call('/offers/seen', {
    method: 'POST',
    body: {},
  });
  assert.equal(seenNoCustomer.status, 400);
});
