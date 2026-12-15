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
const notificationStore = require('../services/partnerNotificationStore');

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
  notificationStore.resetForTests();
  const partner = await partnerStore.create({
    name: 'Ravi Sharma',
    email: 'ravi@royalkitchens.in',
    restaurantName: 'Paradise Biryani',
    phone: '9876543210',
    city: 'Chennai',
  });
  token = jwt.sign({ sub: partner.id, email: partner.email, role: 'partner' }, process.env.JWT_SECRET);
});

test('partner notifications list by restaurant name and mark read', async () => {
  await notificationStore.create({ restaurantId: 'r_paradise', orderId: 'o1', customerId: 'cust_1', kind: 'order_paid_upi', payload: { txnid: 't1', amountPaise: 12000 } });
  await notificationStore.create({ restaurantId: 'r_other', orderId: 'o2', customerId: 'cust_2', kind: 'order_paid_upi', payload: { txnid: 't2', amountPaise: 9000 } });

  const list = await call('/partner/v1/notifications');
  assert.equal(list.status, 200);
  assert.equal(list.body.notifications.length, 1);
  assert.equal(list.body.unreadCount, 1);
  assert.equal(list.body.notifications[0].order_id, 'o1');
  assert.equal(list.body.notifications[0].read_at, null);

  const id = list.body.notifications[0].id;
  const read = await call(`/partner/v1/notifications/${id}/read`, { method: 'PATCH' });
  assert.equal(read.status, 200);
  assert.ok(read.body.notification.read_at);

  const afterRead = await call('/partner/v1/notifications');
  assert.equal(afterRead.body.unreadCount, 0);

  const other = await call('/partner/v1/notifications/pn_missing/read', { method: 'PATCH' });
  assert.equal(other.status, 404);
});

test('partner notifications mark all read', async () => {
  await notificationStore.create({ restaurantId: 'r_paradise', orderId: 'o3', customerId: 'cust_1', kind: 'order_paid' });
  await notificationStore.create({ restaurantId: 'r_paradise', orderId: 'o4', customerId: 'cust_1', kind: 'order_paid' });
  const all = await call('/partner/v1/notifications/read-all', { method: 'PATCH' });
  assert.equal(all.status, 200);
  assert.equal(all.body.updated, 2);
  const list = await call('/partner/v1/notifications');
  assert.equal(list.body.unreadCount, 0);
});
