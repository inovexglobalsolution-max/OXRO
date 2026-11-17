'use strict';

// In-memory booking cancel flow (no Supabase).
process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';

const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

const dineoutStore = require('../services/dineoutStore');

let server;
let base;

before(async () => {
  const app = require('../index');
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => new Promise((resolve) => server.close(resolve)));

beforeEach(() => {
  dineoutStore.resetForTests();
});

async function call(method, path, body) {
  const res = await fetch(base + path, {
    method,
    headers: { 'Content-Type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const data = await res.json().catch(() => ({}));
  return { status: res.status, data };
}

const get = (p) => call('GET', p);
const post = (p, b) => call('POST', p, b);

test('cancel: flips to cancelled, idempotent on repeat', async () => {
  const created = await post('/dineout/bookings', {
    customerId: 'cust-1',
    restaurantId: 'd_verandah',
    guests: 2,
    slot: '8:00 PM',
  });
  assert.equal(created.status, 201);
  assert.equal(created.data.booking.bookingStatus, 'confirmed');
  const id = created.data.booking.id;
  assert.ok(id);

  const first = await post(`/dineout/bookings/${id}/cancel`, {
    customerId: 'cust-1',
  });
  assert.equal(first.status, 200);
  assert.equal(first.data.booking.bookingStatus, 'cancelled');
  assert.equal(first.data.booking.id, id);
  assert.equal(first.data.duplicate, false);

  const second = await post(`/dineout/bookings/${id}/cancel`, {
    customerId: 'cust-1',
  });
  assert.equal(second.status, 200);
  assert.equal(second.data.duplicate, true);

  const list = await get('/dineout/bookings?customerId=cust-1');
  assert.equal(list.data.bookings.length, 1);
  assert.equal(list.data.bookings[0].bookingStatus, 'cancelled');
});

test('cancel: unknown id → 404', async () => {
  const res = await post('/dineout/bookings/bkg_nope/cancel', {
    customerId: 'cust-1',
  });
  assert.equal(res.status, 404);
  assert.equal(res.data.error, 'Booking not found');
});

test('cancel: scoped to customer — wrong id does not flip another user’s booking', async () => {
  const created = await post('/dineout/bookings', {
    customerId: 'cust-a',
    restaurantId: 'd_verandah',
    guests: 2,
    slot: '8:00 PM',
  });
  assert.equal(created.status, 201);
  const id = created.data.booking.id;

  // Different customer id with the same booking id → 404 (not leaked/visible).
  const wrong = await post(`/dineout/bookings/${id}/cancel`, {
    customerId: 'cust-b',
  });
  assert.equal(wrong.status, 404);

  // Owner can still cancel.
  const owner = await post(`/dineout/bookings/${id}/cancel`, {
    customerId: 'cust-a',
  });
  assert.equal(owner.status, 200);
  assert.equal(owner.data.booking.bookingStatus, 'cancelled');
});
