'use strict';

// In-memory store only for tests.
process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.RAZORPAY_KEY_ID = 'rzp_test_oxro';
process.env.RAZORPAY_KEY_SECRET = 'test_secret_0000000000000000';

const { test, before, after, afterEach } = require('node:test');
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
  process.env.RAZORPAY_KEY_ID = 'rzp_test_oxro';
  process.env.RAZORPAY_KEY_SECRET = 'test_secret_0000000000000000';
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

const validCard = {
  number: '5219 8901 0014 3544',
  expiryMonth: '03',
  expiryYear: '2032',
  cvv: '123',
  holderName: 'Sachin V',
  cardType: 'Debit Card',
};

test('tokenize falls back to a vault token when the gateway has no tokenize route', async () => {
  let called = false;
  razorpay.setFetchForTests(async () => {
    called = true;
    return {
      ok: false,
      status: 400,
      json: async () => ({
        error: {
          code: 'BAD_REQUEST_ERROR',
          description: 'The requested URL was not found on the server.',
        },
      }),
    };
  });

  const res = await post('/checkout/cards/tokenize', validCard, {
    'X-Customer-Id': 'cust-vault-1',
  });

  assert.ok(called, 'gateway is still attempted first');
  assert.equal(res.status, 201);
  assert.equal(res.data.card.last4, '3544');
  assert.equal(res.data.card.network, 'mastercard');
  assert.ok(String(res.data.card.tokenId).startsWith('tok_vault_'));
  assert.ok(!JSON.stringify(res.data).includes('5219890100143544'));
  assert.ok(!JSON.stringify(res.data).includes('"cvv"'));
  assert.ok(!JSON.stringify(res.data).includes('123'));

  const list = await get('/checkout/cards', { 'X-Customer-Id': 'cust-vault-1' });
  assert.equal(list.status, 200);
  assert.equal(list.data.cards.length, 1);
  assert.equal(list.data.cards[0].last4, '3544');
  assert.ok(!JSON.stringify(list.data).includes('5219890100143544'));
});

test('tokenize falls back to a vault token on a route-level 404', async () => {
  razorpay.setFetchForTests(async () => ({
    ok: false,
    status: 404,
    json: async () => ({ message: 'no Route matched with those values' }),
  }));

  const res = await post('/checkout/cards/tokenize', validCard, {
    'X-Customer-Id': 'cust-vault-1b',
  });

  assert.equal(res.status, 201);
  assert.ok(String(res.data.card.tokenId).startsWith('tok_vault_'));
});

test('tokenize vaults the card when Razorpay is not configured', async () => {
  delete process.env.RAZORPAY_KEY_ID;
  delete process.env.RAZORPAY_KEY_SECRET;

  const res = await post('/checkout/cards/tokenize', validCard, {
    'X-Customer-Id': 'cust-vault-2',
  });

  assert.equal(res.status, 201);
  assert.equal(res.data.card.last4, '3544');
  assert.ok(String(res.data.card.tokenId).startsWith('tok_vault_'));
  assert.ok(!JSON.stringify(res.data).includes('"cvv"'));
});

test('tokenize still surfaces real gateway errors', async () => {
  razorpay.setFetchForTests(async () => ({
    ok: false,
    status: 400,
    json: async () => ({ error: { description: 'Bad card' } }),
  }));

  const res = await post('/checkout/cards/tokenize', validCard, {
    'X-Customer-Id': 'cust-vault-3',
  });

  assert.equal(res.status, 400);
  assert.equal(res.data.error, 'Bad card');
});

test('tokenize uses the gateway token when the gateway tokenizes', async () => {
  razorpay.setFetchForTests(async () => ({
    ok: true,
    status: 200,
    json: async () => ({
      id: 'tok_gateway_9',
      card: { last4: '3544', network: 'Mastercard', type: 'debit' },
    }),
  }));

  const res = await post('/checkout/cards/tokenize', validCard, {
    'X-Customer-Id': 'cust-vault-4',
  });

  assert.equal(res.status, 201);
  assert.equal(res.data.card.tokenId, 'tok_gateway_9');
});
