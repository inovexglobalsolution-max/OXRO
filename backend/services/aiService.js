'use strict';

const SYSTEM_PROMPT =
  'You are OXRO AI, the helpful assistant inside the OXRO food delivery app. ' +
  'Answer in the customer language (Tamil-English Tanglish is fine). Keep replies short, ' +
  'warm and practical. Help with food discovery, menu questions, offers, orders, wallet, ' +
  'delivery and account help. Never invent live order status, prices or restaurant data — ' +
  'ask the customer to open the relevant OXRO screen when you do not have the data.';

let fetchImpl = (...args) => fetch(...args);

function setFetchForTests(fn) {
  fetchImpl = fn || ((...args) => fetch(...args));
}

function resetForTests() {
  fetchImpl = (...args) => fetch(...args);
}

function providerConfig() {
  const explicit = String(process.env.AI_PROVIDER || '').trim().toLowerCase();
  if (explicit === 'openai' || (!explicit && process.env.OPENAI_API_KEY)) {
    return {
      provider: 'openai',
      key: String(process.env.OPENAI_API_KEY || '').trim(),
      model: String(process.env.AI_MODEL || 'gpt-4o-mini').trim(),
    };
  }
  if (explicit === 'gemini' || (!explicit && process.env.GEMINI_API_KEY)) {
    return {
      provider: 'gemini',
      key: String(process.env.GEMINI_API_KEY || '').trim(),
      model: String(process.env.AI_MODEL || 'gemini-2.5-flash').trim(),
    };
  }
  return { provider: explicit || '', key: '', model: '' };
}

function httpError(message, status, code) {
  const err = new Error(message);
  err.status = status;
  err.code = code;
  return err;
}

function sanitizeMessages(messages) {
  if (!Array.isArray(messages)) return [];
  return messages
    .slice(-20)
    .map((m) => {
      const role = m && m.role === 'assistant' ? 'assistant' : 'user';
      const content = String((m && m.content) || '').trim().slice(0, 4000);
      return { role, content };
    })
    .filter((m) => m.content);
}

async function callOpenAI(cfg, messages) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 30000);
  try {
    const res = await fetchImpl('https://api.openai.com/v1/chat/completions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${cfg.key}`,
      },
      body: JSON.stringify({
        model: cfg.model,
        temperature: 0.6,
        max_tokens: 500,
        messages: [{ role: 'system', content: SYSTEM_PROMPT }, ...messages],
      }),
      signal: controller.signal,
    });
    const body = await res.json().catch(() => ({}));
    if (!res.ok) {
      throw httpError(
        (body && body.error && body.error.message) || 'AI provider failed',
        502,
        'ai_provider_error',
      );
    }
    const reply = body?.choices?.[0]?.message?.content;
    if (!reply) throw httpError('AI provider returned no reply', 502, 'ai_empty_reply');
    return String(reply).trim();
  } catch (err) {
    if (err.name === 'AbortError') {
      throw httpError('AI provider timed out', 504, 'ai_timeout');
    }
    throw err;
  } finally {
    clearTimeout(timer);
  }
}

async function callGemini(cfg, messages) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 30000);
  try {
    const url =
      `https://generativelanguage.googleapis.com/v1beta/models/` +
      `${encodeURIComponent(cfg.model)}:generateContent?key=${encodeURIComponent(cfg.key)}`;
    const contents = messages.map((m) => ({
      role: m.role === 'assistant' ? 'model' : 'user',
      parts: [{ text: m.content }],
    }));
    const res = await fetchImpl(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: SYSTEM_PROMPT }] },
        contents,
        generationConfig: { temperature: 0.6, maxOutputTokens: 500 },
      }),
      signal: controller.signal,
    });
    const body = await res.json().catch(() => ({}));
    if (!res.ok) {
      throw httpError(
        (body && body.error && body.error.message) || 'AI provider failed',
        502,
        'ai_provider_error',
      );
    }
    const reply = body?.candidates?.[0]?.content?.parts
      ?.map((p) => p.text || '')
      .join('');
    if (!reply) throw httpError('AI provider returned no reply', 502, 'ai_empty_reply');
    return String(reply).trim();
  } catch (err) {
    if (err.name === 'AbortError') {
      throw httpError('AI provider timed out', 504, 'ai_timeout');
    }
    throw err;
  } finally {
    clearTimeout(timer);
  }
}

async function chat(rawMessages) {
  const cfg = providerConfig();
  if (!cfg.provider || !cfg.key) {
    throw httpError(
      'OXRO AI is not configured on the server',
      503,
      'ai_not_configured',
    );
  }
  const messages = sanitizeMessages(rawMessages);
  if (messages.length === 0) {
    throw httpError('messages are required', 400, 'missing_field');
  }
  if (cfg.provider === 'openai') return callOpenAI(cfg, messages);
  if (cfg.provider === 'gemini') return callGemini(cfg, messages);
  throw httpError(`Unsupported AI provider: ${cfg.provider}`, 500, 'ai_bad_provider');
}

module.exports = { chat, setFetchForTests, resetForTests, providerConfig };
