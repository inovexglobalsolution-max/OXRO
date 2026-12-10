'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';

const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

const addressStore = require('../services/addressStore');
const orderStore = require('../services/orderStore');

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
  addressStore.resetForTests();
  orderStore.resetForTests();
});

async function post(path, body) {
  const res = await fetch(`${base}${path}`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify(body),
  });
  const data = await res.json().catch(() => null);
  return { status: res.status, data };
}

async function get(path) {
  const res = await fetch(`${base}${path}`);
  const data = await res.json().catch(() => null);
  return { status: res.status, data };
}

function billFor(itemsTotalPaise) {
  return {
    itemSubtotalPaise: itemsTotalPaise,
    deliveryFeePaise: 4000,
    platformFeePaise: 1439,
    gstPaise: 0,
    discountPaise: 0,
    tipPaise: 0,
    smallCartFeePaise: itemsTotalPaise < 20000 ? 1000 : 0,
    totalPaise:
      itemsTotalPaise + 4000 + 1439 + (itemsTotalPaise < 20000 ? 1000 : 0),
    grandTotalPaise:
      itemsTotalPaise + 4000 + 1439 + (itemsTotalPaise < 20000 ? 1000 : 0),
  };
}

test('address create dedupes same content for same customer', async () => {
  const a = await post('/addresses', {
    customerId: 'cust-addr',
    label: 'Home',
    name: 'Sachin V',
    phone: '9876543210',
    line: '230 g1 Sri PR Arcade - Itteri Road, Ram Nagar, Meyyanur, Salem',
    city: 'Salem',
    pin: '636004',
  });
  assert.equal(a.status, 201);
  const b = await post('/addresses', {
    customerId: 'cust-addr',
    label: 'Office',
    name: 'S V',
    phone: '+91 98765 43210',
    line: '230 g1 Sri PR Arcade - Itteri Road, Ram Nagar, Meyyanur, Salem',
    city: 'Salem',
    pin: '636004',
  });
  assert.equal(b.status, 200);
  assert.equal(b.data.duplicate, true);
  assert.equal(b.data.address.id, a.data.address.id);

  const list = await get('/addresses?customerId=cust-addr');
  assert.equal(list.status, 200);
  assert.equal(list.data.addresses.length, 1);
});

test('checkout accepts address snapshot without coordinates and validates cash amount', async () => {
  const snapshot = {
    id: 'a1',
    label: 'Home',
    name: 'Test User',
    phone: '9876543210',
    line: '123 Main Street',
    city: 'Chennai',
    pin: '600001',
  };
  const bad = await post('/checkout/place', {
    customerId: 'cust-1',
    orderId: 'OXRO_BAD_CASH',
    products: [{ id: '1', name: 'x', image: '', price: 799, mrp: 999, qty: 1 }],
    distanceKm: 1.5,
    paymentMethod: 'cod',
    cashAmountPaise: 100,
    deliveryAddressSnapshot: snapshot,
  });
  assert.equal(bad.status, 400);

  const ok = await post('/checkout/place', {
    customerId: 'cust-1',
    orderId: 'OXRO_OK_CASH',
    products: [{ id: '1', name: 'x', image: '', price: 799, mrp: 999, qty: 1 }],
    distanceKm: 1.5,
    paymentMethod: 'cod',
    cashAmountPaise: 200000,
    deliveryAddressSnapshot: snapshot,
  });
  assert.equal(ok.status, 201);
  assert.equal(ok.data.order.deliveryAddressSnapshot.id, 'a1');
  assert.equal(ok.data.order.cashAmountPaise, 200000);
});
