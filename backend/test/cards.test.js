'use strict';

// In-memory store only for tests.
process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.RAZORPAY_KEY_ID = 'rzp_test_oxro';
process.env.RAZORPAY_KEY_SECRET = 'test_secret_0000000000000000';

const { test, before, after, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

const razorpay = require('../services/razorpay');

let server;
let base;

before(async () => {
  const app = require('../index');
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => new Promise((resolve) => server.close(resolve)));

afterEach(() => {
  razorpay.setFetchForTests(null);
});

async function post(path, body, headers = {}) {
  const res = await fetch(base + path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...headers },
    body: JSON.stringify(body),
  });
  const data = await res.json().catch(() => ({}));
  return { status: res.status, data };
}

async function get(path, headers = {}) {
  const res = await fetch(base + path, { headers });
  const data = await res.json().catch(() => ({}));
  return { status: res.status, data };
}

test('tokenize card saves only masked card, no PAN/CVV stored', async () => {
  let capturedBody = null;
  razorpay.setFetchForTests(async (url, opts = {}) => {
    capturedBody = JSON.parse(opts.body || '{}');
    return {
      ok: true,
      status: 200,
      json: async () => ({
        id: 'tok_test_123',
        card: { last4: '1111', network: 'Visa', type: 'debit' },
      }),
    };
  });

  const res = await post(
    '/checkout/cards/tokenize',
    {
      number: '4111 1111 1111 1111',
      expiryMonth: '12',
      expiryYear: '2030',
      cvv: '123',
      holderName: 'Sachin V',
      cardType: 'Debit Card',
    },
    { 'X-Customer-Id': 'cust-card-1' },
  );

  assert.equal(res.status, 201);
  assert.equal(res.data.card.last4, '1111');
  assert.equal(res.data.card.network, 'visa');
  assert.equal(res.data.card.maskedNumber, '•••• 1111');
  assert.ok(!JSON.stringify(res.data).includes('4111111111111111'));
  assert.ok(!JSON.stringify(res.data).includes('"cvv"'));
  assert.equal(capturedBody.card.number, '4111111111111111'); // sent to gateway only
  assert.equal(capturedBody.card.cvv, '123');

  const list = await get('/checkout/cards', { 'X-Customer-Id': 'cust-card-1' });
  assert.equal(list.status, 200);
  assert.equal(list.data.cards.length, 1);
  assert.equal(list.data.cards[0].last4, '1111');
  assert.ok(!JSON.stringify(list.data).includes('4111111111111111'));
  assert.ok(!JSON.stringify(list.data).includes('"cvv"'));
});

test('tokenize rejects invalid card number', async () => {
  const res = await post(
    '/checkout/cards/tokenize',
    {
      number: '4111 1111 1111 1112',
      expiryMonth: '12',
      expiryYear: '2030',
      cvv: '123',
      holderName: 'Sachin V',
      cardType: 'Debit Card',
    },
    { 'X-Customer-Id': 'cust-card-2' },
  );
  assert.equal(res.status, 400);
});

test('tokenize returns gateway error cleanly', async () => {
  razorpay.setFetchForTests(async () => ({
    ok: false,
    status: 400,
    json: async () => ({ error: { description: 'Bad card' } }),
  }));
  const res = await post(
    '/checkout/cards/tokenize',
    {
      number: '4111 1111 1111 1111',
      expiryMonth: '12',
      expiryYear: '2030',
      cvv: '123',
      holderName: 'Sachin V',
      cardType: 'Debit Card',
    },
    { 'X-Customer-Id': 'cust-card-3' },
  );
  assert.equal(res.status, 400);
  assert.equal(res.data.error, 'Bad card');
});
