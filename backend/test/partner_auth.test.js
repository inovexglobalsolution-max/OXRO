'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.SUPABASE_PUBLISHABLE_KEY = '';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'test-secret';

const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

const emailAuth = require('../services/emailAuth');
const partnerStore = require('../services/partnerStore');

let server;
let base;
let sendCalls;
let verifyCalls;
let nextVerifyError;

function mockClient() {
  return {
    auth: {
      signInWithOtp: async ({ email, options }) => {
        sendCalls.push({ email, options });
        return { data: {}, error: null };
      },
      verifyOtp: async ({ email, token, type }) => {
        verifyCalls.push({ email, token, type });
        if (nextVerifyError) return { data: {}, error: nextVerifyError };
        return { data: { user: { id: 'user-123' }, session: null }, error: null };
      },
    },
  };
}

before(async () => {
  const app = require('../index');
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => {
  emailAuth.resetForTests();
  return new Promise((resolve) => server.close(resolve));
});

beforeEach(() => {
  partnerStore.resetForTests();
  emailAuth.resetForTests();
  emailAuth.setClientForTests(mockClient());
  sendCalls = [];
  verifyCalls = [];
  nextVerifyError = null;
});

async function call(path, body, method = 'POST', headers = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...headers },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const data = await res.json().catch(() => ({}));
  return { status: res.status, data };
}

const signup = {
  name: 'Ravi Sharma',
  email: 'ravi@royalkitchens.in',
  restaurantName: 'Royal Kitchens',
  phone: '9876543210',
  city: 'Chennai',
};

test('register creates an unverified partner and sends OTP', async () => {
  const { status, data } = await call('/partner/v1/auth/register', signup);
  assert.equal(status, 201);
  assert.equal(data.sent, true);
  assert.equal(sendCalls.length, 1);
  assert.equal(sendCalls[0].email, signup.email);
});

test('register rejects missing fields', async () => {
  const { status } = await call('/partner/v1/auth/register', { email: 'a@b.co' });
  assert.equal(status, 400);
});

test('signup verify marks verified and returns NO token', async () => {
  await call('/partner/v1/auth/register', signup);
  const { status, data } = await call('/partner/v1/auth/signup/verify-otp', {
    email: signup.email,
    token: '123456',
  });
  assert.equal(status, 200);
  assert.equal(data.verified, true);
  assert.equal(data.token, undefined);
});

test('signup verify for unknown email returns 404', async () => {
  const { status } = await call('/partner/v1/auth/signup/verify-otp', {
    email: 'ghost@b.co',
    token: '123456',
  });
  assert.equal(status, 404);
});

test('login requires an existing partner', async () => {
  const { status } = await call('/partner/v1/auth/login/send-otp', {
    email: 'nobody@x.in',
  });
  assert.equal(status, 404);
});

test('full flow: register -> signup verify -> login OTP -> dashboard token', async () => {
  await call('/partner/v1/auth/register', signup);
  await call('/partner/v1/auth/signup/verify-otp', { email: signup.email, token: '111111' });

  const send = await call('/partner/v1/auth/login/send-otp', { email: signup.email });
  assert.equal(send.status, 200);

  const verify = await call('/partner/v1/auth/login/verify-otp', {
    email: signup.email,
    token: '222222',
  });
  assert.equal(verify.status, 200);
  assert.ok(verify.data.token);
  assert.equal(verify.data.partner.email, signup.email);
  assert.equal(verify.data.partner.restaurantName, 'Royal Kitchens');

  const me = await call('/partner/v1/auth/me', undefined, 'GET', {
    Authorization: `Bearer ${verify.data.token}`,
  });
  assert.equal(me.status, 200);
  assert.equal(me.data.partner.email, signup.email);
});

test('logout returns loggedOut true', async () => {
  const { status, data } = await call('/partner/v1/auth/logout');
  assert.equal(status, 200);
  assert.equal(data.loggedOut, true);
});

test('me rejects missing token', async () => {
  const { status } = await call('/partner/v1/auth/me', undefined, 'GET');
  assert.equal(status, 401);
});

test('me rejects customer-role token', async () => {
  const jwt = require('jsonwebtoken');
  const token = jwt.sign({ sub: 'x', email: 'a@b.co', role: 'customer' }, process.env.JWT_SECRET);
  const { status } = await call('/partner/v1/auth/me', undefined, 'GET', {
    Authorization: `Bearer ${token}`,
  });
  assert.equal(status, 401);
});

test('invalid OTP returns 401 from supabase error mapping', async () => {
  await call('/partner/v1/auth/register', signup);
  nextVerifyError = { message: 'invalid', status: 400 };
  const { status } = await call('/partner/v1/auth/login/verify-otp', {
    email: signup.email,
    token: '000000',
  });
  assert.equal(status, 401);
});
