'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';

const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const http = require('node:http');

const app = require('../index');
const profileStore = require('../services/profileStore');
const orderStore = require('../services/orderStore');
const supportStore = require('../services/supportStore');
const voiceStore = require('../services/voiceCallStore');
const sarvamClient = require('../services/sarvamClient');
const callbackService = require('../services/callbackService');
const { issueCustomerToken } = require('../utils/customerToken');

let server;
let base;
let lastRequest;
let mockResponse;

const CUSTOMER = 'cust-voice';
const OTHER = 'cust-other';
const SECRET = 'whsec_test_secret';

function configure(enabled = true) {
  process.env.SARVAM_API_KEY = enabled ? 'test-api-key' : '';
  process.env.SARVAM_ORG_ID = enabled ? 'org_test' : '';
  process.env.SARVAM_WORKSPACE_ID = enabled ? 'ws_test' : '';
  process.env.SARVAM_AGENT_ID = enabled ? 'agent_test' : '';
  process.env.SARVAM_AGENT_VERSION = enabled ? '3' : '';
  process.env.SARVAM_CONNECTION_ID = enabled ? 'conn_test' : '';
  process.env.SARVAM_PHONE_NUMBER = enabled ? '+918000000001' : '';
  process.env.SARVAM_WEBHOOK_URL = enabled ? 'https://example.com/voice/webhook' : '';
  process.env.SARVAM_WEBHOOK_SECRET = enabled ? SECRET : '';
  process.env.OXRO_AI_TOOL_KEY = 'tool_test_key';
  process.env.ADMIN_API_KEY = 'admin_test_key';
  process.env.JWT_SECRET = 'jwt_test_secret';
}

before(async () => {
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => new Promise((resolve) => server.close(resolve)));

beforeEach(async () => {
  configure(true);
  profileStore.resetForTests();
  orderStore.resetForTests();
  supportStore.resetForTests();
  voiceStore.resetForTests();
  sarvamClient.resetForTests();
  callbackService.resetForTests();
  callbackService.setNowForTests(() => new Date('2026-11-29T10:00:00Z'));
  lastRequest = null;
  mockResponse = () => ({ ok: true, json: async () => ({ attempt_id: 'att_test_1' }) });
  sarvamClient.setFetchForTests(async (url, options) => {
    lastRequest = { url, options };
    return mockResponse(url, options);
  });
  await profileStore.upsert(CUSTOMER, { phone: '+919876543210', name: 'Voice Test' });
  await profileStore.upsert(OTHER, { phone: '+919999999999' });
  await orderStore.create({
    id: 'OXROVOICE1',
    customerId: CUSTOMER,
    date: 'Today',
    status: 'shipped',
    products: [{ name: 'Paneer Bowl', quantity: 1 }],
    bill: { total: 249 },
  });
});

function call(method, path, body, headers = {}) {
  return fetch(base + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...headers },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
}

function token(customerId = CUSTOMER) {
  return `Bearer ${issueCustomerToken(customerId).accessToken}`;
}

function signedWebhook(payload, { signature = 'valid', timestamp } = {}) {
  const raw = JSON.stringify(payload);
  const ts = timestamp || String(Date.now());
  const sig =
    signature === 'valid'
      ? crypto.createHmac('sha256', SECRET).update(`${ts}.`).update(raw).digest('hex')
      : 'deadbeef';
  return fetch(base + '/voice/webhook', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Sarvam-Timestamp': ts,
      'Sarvam-Signature': sig,
    },
    body: raw,
  });
}

test('voice: missing configuration returns 503 without calling Sarvam', async () => {
  configure(false);
  const res = await call('POST', '/voice/call', { kind: 'ai' }, { Authorization: token() });
  const data = await res.json();
  assert.equal(res.status, 503);
  assert.equal(data.code, 'voice_not_configured');
  assert.equal(lastRequest, null);
});

test('voice: token is required and derived identity is used', async () => {
  const unauth = await call('POST', '/voice/call', { kind: 'ai' });
  assert.equal(unauth.status, 401);
  assert.equal((await unauth.json()).code, 'auth_required');
  const res = await call('POST', '/voice/call', { kind: 'ai' }, { Authorization: token() });
  assert.equal(res.status, 201);
  const data = await res.json();
  assert.equal(data.call.status, 'calling');
  assert.equal(data.call.attemptId, 'att_test_1');
  assert.ok(lastRequest.url.includes('/api/outbounds/v1/orgs/org_test/workspaces/ws_test/outbounds'));
  assert.equal(lastRequest.options.headers['X-API-Key'], 'test-api-key');
  const body = JSON.parse(lastRequest.options.body);
  assert.equal(body.app_config.app_id, 'agent_test');
  assert.equal(body.app_config.app_version, 3);
  assert.equal(body.user_config.user_phone_number, '+919876543210');
  assert.equal(body.app_config.agent_variables.oxro_customer_id, CUSTOMER);
  assert.equal(body.app_config.app_overrides.initial_language_name, 'Tamil');
});

test('voice: another customer order is rejected before any call', async () => {
  const res = await call(
    'POST',
    '/voice/call',
    { kind: 'ai', orderId: 'OXROVOICE1' },
    { Authorization: token(OTHER) },
  );
  assert.equal(res.status, 404);
  assert.equal((await res.json()).code, 'invalid_order');
  assert.equal(lastRequest, null);
});

test('voice: duplicate callback within the window is blocked', async () => {
  const first = await call('POST', '/voice/call', { kind: 'ai' }, { Authorization: token() });
  assert.equal(first.status, 201);
  const second = await call('POST', '/voice/call', { kind: 'ai' }, { Authorization: token() });
  assert.equal(second.status, 409);
  assert.equal((await second.json()).code, 'duplicate_callback');
});

test('voice: Sarvam failure maps to a safe error and leaves a failed call record', async () => {
  mockResponse = () => ({ ok: false, status: 401, headers: { get: () => null } });
  const res = await call('POST', '/voice/call', { kind: 'ai' }, { Authorization: token() });
  assert.equal(res.status, 502);
  const data = await res.json();
  assert.equal(data.code, 'sarvam_auth_failed');
  assert.ok(!JSON.stringify(data).includes('test-api-key'));
  const calls = await voiceStore.list({ customerId: CUSTOMER });
  assert.equal(calls.length, 1);
  assert.equal(calls[0].status, 'failed');
});

test('complaint: callback is requested but Sarvam failure never blocks submission', async () => {
  mockResponse = () => ({ ok: false, status: 500, headers: { get: () => null } });
  const res = await call(
    'POST',
    '/support/tickets',
    { source: 'order', categoryId: 'delayed', categoryLabel: 'Order delayed', note: 'Late', requestCallback: true },
    { Authorization: token() },
  );
  assert.equal(res.status, 201);
  const data = await res.json();
  assert.equal(data.ticket.requestCallback, true);
  assert.equal(data.callback.state, 'failed');
  assert.equal(data.callback.code, 'sarvam_unavailable');
  const ticket = await supportStore.findById(CUSTOMER, data.ticket.id);
  assert.equal(ticket.callbackAttempts, 1);
});

test('complaint: callback requires a verified token', async () => {
  const res = await call('POST', '/support/tickets', { categoryId: 'delayed', requestCallback: true });
  assert.equal(res.status, 401);
  assert.equal((await res.json()).code, 'auth_required');
});

test('webhook: signed outcome updates the call and the linked ticket', async () => {
  const started = await call('POST', '/voice/call', { kind: 'ai' }, { Authorization: token() });
  const callId = (await started.json()).call.id;
  const payload = {
    attempt_id: 'att_test_1',
    status: 'connected',
    channel_info: { channel_type: 'v2v', channel_provider: 'exotel', agent_phone_number: '+918000000001' },
    app_id: 'agent_test',
    app_version: 3,
    duration: 42.5,
    interaction_id: '20261129/abc',
    final_agent_variables: { oxro_outcome: 'resolved' },
    webhook_config: { url: 'https://example.com/voice/webhook', metadata: { customer_id: CUSTOMER, ticket_id: null } },
    interaction_transcript: [{ role: 'agent', en_text: 'Hello' }],
  };
  const res = await signedWebhook(payload);
  assert.equal(res.status, 200);
  const stored = await voiceStore.get(callId);
  assert.equal(stored.status, 'completed');
  assert.equal(stored.outcome, 'resolved');
  assert.equal(stored.durationSeconds, 42.5);
  assert.equal(stored.transcript.length, 1);
  const duplicate = await signedWebhook(payload);
  assert.equal(duplicate.status, 200);
  assert.equal((await voiceStore.get(callId)).status, 'completed');
});

test('webhook: invalid signature and stale timestamp are rejected', async () => {
  const payload = { attempt_id: 'att_bad', status: 'failed' };
  const bad = await signedWebhook(payload, { signature: 'bad' });
  assert.equal(bad.status, 400);
  assert.equal((await bad.json()).code, 'invalid_signature');
  const stale = await signedWebhook(payload, { timestamp: String(Date.now() - 10 * 60 * 1000) });
  assert.equal(stale.status, 400);
});

test('webhook: Tamil, Tanglish and English scenarios are all recorded', async () => {
  const scenarios = [
    {
      transcript: [{ role: 'user', en_text: 'Order late, delivery problem' }],
      variables: { oxro_outcome: 'callback' },
    },
    {
      transcript: [{ role: 'user', en_text: 'Order late aagiruchu, refund vanthala?' }],
      variables: { oxro_outcome: 'callback' },
    },
    {
      transcript: [{ role: 'user', en_text: 'My order was delayed and the partner is not answering' }],
      variables: { oxro_outcome: 'escalated' },
    },
  ];
  for (let i = 0; i < scenarios.length; i++) {
    const attemptId = `att_lang_${i}`;
    const call = await voiceStore.create({
      customerId: CUSTOMER,
      attemptId,
      phone: '+919876543210',
    });
    const res = await signedWebhook({
      attempt_id: attemptId,
      status: 'connected',
      app_id: 'agent_test',
      app_version: 3,
      duration: 20 + i,
      final_agent_variables: scenarios[i].variables,
      webhook_config: {
        url: 'https://example.com/voice/webhook',
        metadata: { customer_id: CUSTOMER, ticket_id: null },
      },
      interaction_transcript: scenarios[i].transcript,
    });
    assert.equal(res.status, 200);
    const stored = await voiceStore.get(call.id);
    assert.equal(stored.transcript.length, 1);
    assert.equal(stored.status, i === 2 ? 'escalated' : 'callback_required');
    assert.equal(stored.outcome, i === 2 ? 'escalated' : 'callback_needed');
  }
});

test('AI tools: key required, order ownership enforced, no full phone exposed', async () => {
  const noKey = await call('GET', '/ai/customer?customerId=' + CUSTOMER);
  assert.equal(noKey.status, 401);
  const header = { 'X-OXRO-AI-Key': 'tool_test_key' };
  const customer = await call('GET', '/ai/customer?customerId=' + CUSTOMER, undefined, header);
  assert.equal(customer.status, 200);
  const customerData = await customer.json();
  assert.equal(customerData.customer.phoneMasked, '+91******3210');
  assert.ok(!JSON.stringify(customerData).includes('9876543210'));
  const forbidden = await call('GET', '/ai/order/OXROVOICE1?customerId=' + OTHER, undefined, header);
  assert.equal(forbidden.status, 404);
  const allowed = await call('GET', '/ai/order/OXROVOICE1?customerId=' + CUSTOMER, undefined, header);
  assert.equal(allowed.status, 200);
  assert.equal((await allowed.json()).order.status, 'shipped');
});

test('AI tools: complaint create and scoped update', async () => {
  const header = { 'X-OXRO-AI-Key': 'tool_test_key' };
  const created = await call(
    'POST',
    '/ai/complaint',
    { customerId: CUSTOMER, categoryId: 'missing_item', categoryLabel: 'Item missing', orderId: 'OXROVOICE1', note: 'Missing item' },
    header,
  );
  assert.equal(created.status, 201);
  const ticket = (await created.json()).ticket;
  const updated = await call(
    'PATCH',
    `/ai/complaint/${ticket.id}`,
    { customerId: CUSTOMER, status: 'In Progress' },
    header,
  );
  assert.equal(updated.status, 200);
  assert.equal((await updated.json()).ticket.status, 'In Progress');
  const wrongOwner = await call(
    'PATCH',
    `/ai/complaint/${ticket.id}`,
    { customerId: OTHER, status: 'Resolved' },
    header,
  );
  assert.equal(wrongOwner.status, 404);
});

test('voice: phone saved under an email identity is usable for callbacks', async () => {
  const emailCustomer = 'cust-voice@example.com';
  await profileStore.upsert(emailCustomer, { email: 'voice@example.com', phone: '' });
  const saved = await call(
    'PUT',
    '/profile/me',
    { customerId: 'cust-919876543210', email: 'voice@example.com', phone: '+919876543210' },
    { Authorization: token(emailCustomer) },
  );
  assert.equal(saved.status, 200);
  const started = await call(
    'POST',
    '/voice/call',
    { kind: 'ai' },
    { Authorization: token(emailCustomer) },
  );
  assert.equal(started.status, 201);
  assert.equal(JSON.parse(lastRequest.options.body).user_config.user_phone_number, '+919876543210');
});

test('admin: call review needs the admin key', async () => {
  const noKey = await call('GET', '/voice/admin/calls');
  assert.equal(noKey.status, 401);
  const started = await call('POST', '/voice/call', { kind: 'ai' }, { Authorization: token() });
  assert.equal(started.status, 201);
  const res = await call('GET', '/voice/admin/calls?customerId=' + CUSTOMER, undefined, { 'X-Admin-Key': 'admin_test_key' });
  assert.equal(res.status, 200);
  assert.equal((await res.json()).calls.length, 1);
});

test('voice: phone number is required and human requests create a call', async () => {
  await profileStore.upsert(CUSTOMER, { phone: '' });
  const noPhone = await call('POST', '/voice/call', { kind: 'ai' }, { Authorization: token() });
  assert.equal(noPhone.status, 400);
  assert.equal((await noPhone.json()).code, 'phone_unavailable');
  await profileStore.upsert(CUSTOMER, { phone: '+919876543210' });
  const human = await call('POST', '/voice/call', { kind: 'human' }, { Authorization: token() });
  assert.equal(human.status, 201);
  assert.equal(JSON.parse(lastRequest.options.body).app_config.agent_variables.oxro_request, 'human_support');
});
