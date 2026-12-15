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
const openStatusStore = require('../services/partnerOpenStatusStore');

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
  openStatusStore.resetForTests();
  const partner = await partnerStore.create({
    name: 'Ravi Sharma',
    email: 'ravi@royalkitchens.in',
    restaurantName: 'Royal Kitchens',
    phone: '9876543210',
    city: 'Chennai',
  });
  token = jwt.sign({ sub: partner.id, email: partner.email, role: 'partner' }, process.env.JWT_SECRET);
});

test('open status defaults to true and can be toggled', async () => {
  const first = await call('/partner/v1/restaurant/open-status');
  assert.equal(first.status, 200);
  assert.equal(first.body.isOpen, true);

  const updated = await call('/partner/v1/restaurant/open-status', {
    method: 'PATCH',
    body: { isOpen: false },
  });
  assert.equal(updated.status, 200);
  assert.equal(updated.body.isOpen, false);

  const second = await call('/partner/v1/restaurant/open-status');
  assert.equal(second.body.isOpen, false);
});

test('open status requires auth and validates body', async () => {
  const missing = await call('/partner/v1/restaurant/open-status', { auth: false });
  assert.equal(missing.status, 401);

  const bad = await call('/partner/v1/restaurant/open-status', {
    method: 'PATCH',
    body: { isOpen: 'yes' },
  });
  assert.equal(bad.status, 400);
});
