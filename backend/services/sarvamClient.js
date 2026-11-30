'use strict';

const { config, configured, notConfiguredError } = require('../config/sarvam');

const BASE = 'https://apps.sarvam.ai/api';
const ALLOWED_LANGUAGES = new Set([
  'Bengali',
  'Gujarati',
  'Kannada',
  'Malayalam',
  'Marathi',
  'Odia',
  'Punjabi',
  'Sanskrit',
  'Tamil',
  'Telugu',
  'Hindi',
  'English',
  'Assamese',
]);

let fetchImpl = (...args) => fetch(...args);

function setFetchForTests(fn) {
  fetchImpl = fn;
}

function resetForTests() {
  fetchImpl = (...args) => fetch(...args);
}

function error(status, code, message) {
  const err = new Error(message);
  err.status = status;
  err.code = code;
  return err;
}

function e164(phone) {
  return typeof phone === 'string' && /^\+[1-9]\d{7,14}$/.test(phone.trim());
}

async function request(url, options, code) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 10000);
  let response;
  try {
    response = await fetchImpl(url, { ...options, signal: controller.signal });
  } catch (_) {
    clearTimeout(timer);
    throw error(502, code, 'Voice service is unavailable');
  }
  clearTimeout(timer);
  if (response.ok) {
    return response.json().catch(() => ({}));
  }
  if (response.status === 401 || response.status === 403) {
    throw error(502, 'sarvam_auth_failed', 'Voice service is unavailable');
  }
  if (response.status === 422) {
    throw error(422, 'sarvam_invalid_request', 'Voice request was rejected');
  }
  if (response.status === 429) {
    throw error(429, 'sarvam_busy', 'Voice service is busy — try again shortly');
  }
  throw error(502, code, 'Voice service is unavailable');
}

function outboundsUrl(c) {
  return (
    `${BASE}/outbounds/v1/orgs/${encodeURIComponent(c.orgId)}` +
    `/workspaces/${encodeURIComponent(c.workspaceId)}/outbounds`
  );
}

function analyticsUrl(c, suffix) {
  return (
    `${BASE}/analytics/v1/${encodeURIComponent(c.orgId)}` +
    `/${encodeURIComponent(c.workspaceId)}/${encodeURIComponent(c.agentId)}/${suffix}`
  );
}

async function createOutbound({ phoneNumber, customerId, ticketId, orderId, kind }) {
  if (!configured()) throw notConfiguredError();
  if (!e164(phoneNumber)) throw error(400, 'phone_unavailable', 'A valid phone number is required');
  const c = config();
  const body = {
    app_config: {
      app_id: c.agentId,
      app_version: c.agentVersion,
      connection_config: {
        connection_id: c.connectionId,
        agent_phone_number: c.phoneNumber,
      },
      agent_variables: {
        oxro_customer_id: String(customerId),
        oxro_ticket_id: ticketId ? String(ticketId) : '',
        oxro_order_id: orderId ? String(orderId) : '',
        oxro_request: kind === 'human' ? 'human_support' : 'ai_support',
      },
      app_overrides: {
        initial_language_name: ALLOWED_LANGUAGES.has(c.initialLanguage)
          ? c.initialLanguage
          : 'Tamil',
      },
    },
    user_config: { user_phone_number: phoneNumber.trim() },
  };
  if (c.webhookUrl) {
    body.webhook_config = {
      url: c.webhookUrl,
      metadata: {
        customer_id: String(customerId),
        ticket_id: ticketId ? String(ticketId) : null,
        kind: kind === 'human' ? 'human_support' : 'ai_support',
      },
    };
  }
  const data = await request(
    outboundsUrl(c),
    {
      method: 'POST',
      headers: { 'X-API-Key': c.apiKey, 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    },
    'sarvam_unavailable',
  );
  const attemptId = data && data.attempt_id;
  if (!attemptId || typeof attemptId !== 'string') {
    throw error(502, 'sarvam_unavailable', 'Voice service is unavailable');
  }
  return { attemptId };
}

async function listAttempts({ start, end, limit = 50 } = {}) {
  if (!configured()) throw notConfiguredError();
  const c = config();
  const query = new URLSearchParams({
    start_datetime: start,
    end_datetime: end,
    limit: String(limit),
    sort_by: 'attempted_at',
    sort_order: 'desc',
  });
  return request(
    `${analyticsUrl(c, 'attempts')}?${query.toString()}`,
    { method: 'GET', headers: { 'X-API-Key': c.apiKey } },
    'sarvam_unavailable',
  );
}

async function getTranscript(interactionId) {
  if (!configured()) throw notConfiguredError();
  const c = config();
  return request(
    `${analyticsUrl(c, `transcripts/${encodeURIComponent(interactionId)}`)}`,
    { method: 'GET', headers: { 'X-API-Key': c.apiKey } },
    'sarvam_unavailable',
  );
}

module.exports = {
  configured,
  setFetchForTests,
  resetForTests,
  createOutbound,
  listAttempts,
  getTranscript,
};
