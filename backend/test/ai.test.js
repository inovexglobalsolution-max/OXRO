'use strict';

process.env.SUPABASE_URL = '';
process.env.SUPABASE_SECRET_KEY = '';
process.env.SUPABASE_PUBLISHABLE_KEY = '';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'test-secret';

const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');

const aiService = require('../services/aiService');

let server;
let base;

async function call(path, body) {
  const res = await fetch(base + path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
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

beforeEach(() => {
  aiService.resetForTests();
  process.env.AI_PROVIDER = '';
  delete process.env.OPENAI_API_KEY;
  delete process.env.GEMINI_API_KEY;
  delete process.env.AI_MODEL;
});

test('returns 503 ai_not_configured when no provider key exists', async () => {
  const res = await call('/ai/chat', {
    messages: [{ role: 'user', content: 'Biryani suggest pannu' }],
  });
  assert.equal(res.status, 503);
  assert.equal(res.body.error.code, 'ai_not_configured');
});

test('proxies a configured OpenAI reply', async () => {
  process.env.AI_PROVIDER = 'openai';
  process.env.OPENAI_API_KEY = 'test-key';
  process.env.AI_MODEL = 'test-model';
  let captured;
  aiService.setFetchForTests(async (url, options) => {
    captured = { url, options };
    return {
      ok: true,
      json: async () => ({
        choices: [{ message: { content: 'BBQ Nation try pannunga!' } }],
      }),
    };
  });

  const res = await call('/ai/chat', {
    messages: [{ role: 'user', content: 'Dinner suggest pannu' }],
  });
  assert.equal(res.status, 200);
  assert.equal(res.body.reply, 'BBQ Nation try pannunga!');
  assert.match(captured.url, /api\.openai\.com/);
  const sent = JSON.parse(captured.options.body);
  assert.equal(sent.model, 'test-model');
  assert.equal(sent.messages.at(-1).content, 'Dinner suggest pannu');
});

test('rejects empty messages', async () => {
  process.env.AI_PROVIDER = 'openai';
  process.env.OPENAI_API_KEY = 'test-key';
  aiService.setFetchForTests(async () => ({
    ok: true,
    json: async () => ({ choices: [{ message: { content: 'hi' } }] }),
  }));
  const res = await call('/ai/chat', { messages: [] });
  assert.equal(res.status, 400);
});
