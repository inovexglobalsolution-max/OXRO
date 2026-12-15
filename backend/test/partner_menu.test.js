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
const menuStore = require('../services/partnerMenuStore');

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
  return { status: res.status, body: await res.json().catch(() => ({})) };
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
  menuStore.resetForTests();
  const partner = await partnerStore.create({
    name: 'Ravi Sharma',
    email: 'ravi@royalkitchens.in',
    restaurantName: 'Royal Kitchens',
    phone: '9876543210',
    city: 'Chennai',
  });
  token = jwt.sign({ sub: partner.id, email: partner.email, role: 'partner' }, process.env.JWT_SECRET);
});

test('partner menu CRUD and availability', async () => {
  const created = await call('/partner/v1/menu', {
    method: 'POST',
    body: { name: 'Paneer Tikka', price: 220, category: 'Veg', gstPercent: 5, isAvailable: true },
  });
  assert.equal(created.status, 201);
  assert.equal(created.body.item.name, 'Paneer Tikka');

  const list = await call('/partner/v1/menu');
  assert.equal(list.status, 200);
  assert.equal(list.body.items.length, 1);

  const id = created.body.item.id;
  const updated = await call(`/partner/v1/menu/${id}`, {
    method: 'PUT',
    body: { name: 'Paneer Tikka Dry', price: 240, category: 'Veg', gstPercent: 5, isAvailable: true },
  });
  assert.equal(updated.status, 200);
  assert.equal(updated.body.item.name, 'Paneer Tikka Dry');

  const toggled = await call(`/partner/v1/menu/${id}/availability`, {
    method: 'PATCH',
    body: { isAvailable: false },
  });
  assert.equal(toggled.status, 200);
  assert.equal(toggled.body.item.isAvailable, false);

  const removed = await call(`/partner/v1/menu/${id}`, { method: 'DELETE' });
  assert.equal(removed.status, 200);
  const after = await call('/partner/v1/menu');
  assert.equal(after.body.items.length, 0);
});

test('menu endpoints require partner token and isolate partners', async () => {
  const missing = await call('/partner/v1/menu', { auth: false });
  assert.equal(missing.status, 401);

  await call('/partner/v1/menu', { method: 'POST', body: { name: 'Dosa', price: 80, category: 'Veg' } });
  const other = await partnerStore.create({
    name: 'Other',
    email: 'other@example.com',
    restaurantName: 'Other Kitchen',
    phone: '9876543210',
    city: 'Chennai',
  });
  const otherToken = jwt.sign({ sub: other.id, email: other.email, role: 'partner' }, process.env.JWT_SECRET);
  const res = await fetch(`${base}/partner/v1/menu`, { headers: { Authorization: `Bearer ${otherToken}` } });
  assert.equal(res.status, 200);
  assert.deepEqual((await res.json()).items, []);
});
