'use strict';

const CHATBOT_BASE_URL = process.env.CHATBOT_BASE_URL || '';
const CHATBOT_API_KEY = process.env.CHATBOT_API_KEY || '';

function configured() {
  return Boolean(CHATBOT_BASE_URL && CHATBOT_API_KEY);
}

async function callChatbot(path, body, { retries = 2 } = {}) {
  if (!configured()) {
    const err = new Error('chatbot not configured');
    err.status = 503;
    err.code = 'assistant_unavailable';
    throw err;
  }
  let attempt = 0;
  for (;;) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 10000);
    let response;
    try {
      response = await fetch(CHATBOT_BASE_URL.replace(/\/$/, '') + path, {
        method: 'POST',
        headers: {
          'X-API-Key': CHATBOT_API_KEY,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(body || {}),
        signal: controller.signal,
      });
    } catch (err) {
      clearTimeout(timer);
      if (attempt < retries) {
        attempt += 1;
        await new Promise((r) => setTimeout(r, 500 * 2 ** (attempt - 1)));
        continue;
      }
      const e = new Error('assistant unavailable');
      e.status = 502;
      e.code = 'assistant_unavailable';
      throw e;
    }
    clearTimeout(timer);
    const data = await response.json().catch(() => ({}));
    if (response.ok) return data;
    const retriable = [429, 502, 503, 504].includes(response.status);
    if (retriable && attempt < retries) {
      attempt += 1;
      const retryAfter = Number(response.headers.get('retry-after'));
      const delay = Number.isFinite(retryAfter) && retryAfter > 0
        ? retryAfter * 1000
        : 500 * 2 ** (attempt - 1);
      await new Promise((r) => setTimeout(r, delay));
      continue;
    }
    const err = new Error('chatbot request failed');
    err.status = response.status === 429 ? 429 : 502;
    err.code = response.status === 429 ? 'assistant_busy' : 'assistant_unavailable';
    err.detail = data && data.detail;
    throw err;
  }
}

async function chat(customerId, message) {
  return callChatbot('/chat', { customer_id: customerId, message });
}

async function recommend(customerId, message) {
  return callChatbot('/recommend-food', { customer_id: customerId, message });
}

async function endSession(customerId) {
  return callChatbot(`/session/${encodeURIComponent(customerId)}/end`, {});
}

module.exports = { chat, recommend, endSession, configured };
