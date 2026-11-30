'use strict';

const sarvamConfig = require('../config/sarvam');
const sarvamClient = require('../services/sarvamClient');
const voiceStore = require('../services/voiceCallStore');
const supportStore = require('../services/supportStore');
const profileStore = require('../services/profileStore');
const orderStore = require('../services/orderStore');

const DEDUPE_MS = 30 * 60 * 1000;
const MAX_ATTEMPTS = 2;

let nowFn = () => new Date();

function setNowForTests(fn) {
  nowFn = fn || (() => new Date());
}

function resetForTests() {
  nowFn = () => new Date();
}

function normalizePhone(raw) {
  if (typeof raw !== 'string') return null;
  let value = raw.trim().replace(/[\s-]/g, '');
  if (/^[6-9]\d{9}$/.test(value)) value = `+91${value}`;
  if (!/^\+[1-9]\d{7,14}$/.test(value)) return null;
  return value;
}

function outsideQuietHours() {
  const hour = Number(
    new Intl.DateTimeFormat('en-GB', {
      timeZone: 'Asia/Kolkata',
      hour: '2-digit',
      hour12: false,
    }).format(nowFn()),
  );
  return hour < 8 || hour >= 21;
}

function failure(code, message) {
  return { ok: false, code, message };
}

function statusFor(code) {
  if (code === 'voice_not_configured') return 503;
  if (code === 'phone_unavailable') return 400;
  if (code === 'invalid_order') return 404;
  if (code === 'consent_required') return 403;
  if (code === 'duplicate_callback' || code === 'outside_hours' || code === 'retry_limit') {
    return 409;
  }
  if (code === 'sarvam_busy') return 429;
  if (typeof code === 'string' && code.startsWith('sarvam_')) return 502;
  return 502;
}

async function initiate({ customerId, ticketId = null, orderId = null, kind = 'ai', consent = false, phone: phoneOverride = null }) {
  if (!sarvamConfig.configured()) {
    return failure('voice_not_configured', 'Voice support is being set up');
  }
  if (!consent) return failure('consent_required', 'A callback request is required');
  if (outsideQuietHours()) {
    return failure('outside_hours', 'Callbacks are available between 8am and 9pm');
  }
  const profile = await profileStore.get(customerId);
  const phone = normalizePhone(phoneOverride || (profile && profile.phone));
  if (!phone) return failure('phone_unavailable', 'Add a phone number in your profile first');
  if (orderId) {
    const order = await orderStore.get(String(orderId));
    if (!order || order.customerId !== customerId) {
      return failure('invalid_order', 'Order not found');
    }
  }
  const duplicate = await voiceStore.activeFor(customerId, { ticketId, withinMs: DEDUPE_MS });
  if (duplicate) return failure('duplicate_callback', 'A call is already being arranged');
  let attempt = 1;
  if (ticketId) {
    const ticket = await supportStore.findById(customerId, String(ticketId));
    if (!ticket) return failure('ticket_not_found', 'Request not found');
    attempt = (ticket.callbackAttempts || 0) + 1;
    if (attempt > MAX_ATTEMPTS) return failure('retry_limit', 'Callback limit reached');
  }
  const cfg = sarvamConfig.config();
  const call = await voiceStore.create({
    customerId,
    orderId: orderId || null,
    ticketId: ticketId ? String(ticketId) : null,
    phone,
    agentPhoneNumber: cfg.phoneNumber,
    appId: cfg.agentId,
    appVersion: cfg.agentVersion,
  });
  try {
    const { attemptId } = await sarvamClient.createOutbound({
      phoneNumber: phone,
      customerId,
      ticketId,
      orderId,
      kind,
    });
    const updated = await voiceStore.patch(call.id, { attemptId, status: 'calling' });
    if (ticketId) {
      await supportStore.setCallbackState(customerId, String(ticketId), {
        callbackState: 'initiating',
        callbackAttempts: attempt,
        voiceCallId: call.id,
      });
    }
    return { ok: true, call: updated };
  } catch (err) {
    const code = (err && err.code) || 'call_failed';
    await voiceStore.patch(call.id, { status: 'failed', failureReason: code });
    if (ticketId) {
      await supportStore.setCallbackState(customerId, String(ticketId), {
        callbackState: 'failed',
        callbackAttempts: attempt,
        voiceCallId: call.id,
      });
    }
    return failure(code, code === 'sarvam_busy'
      ? 'Voice service is busy — try again shortly'
      : 'Could not start the call — try again');
  }
}

async function recordWebhook(payload) {
  const result = await voiceStore.applyWebhook(payload || {});
  const meta =
    (payload && payload.webhook_config && payload.webhook_config.metadata) ||
    (payload && payload.metadata) ||
    {};
  const customerId = meta.customer_id || result.call.customerId;
  const ticketId = meta.ticket_id || result.call.ticketId;
  if (customerId && customerId !== 'guest' && ticketId && !result.duplicate) {
    await supportStore.setCallbackState(customerId, String(ticketId), {
      callbackState: result.call.status,
      voiceCallId: result.call.id,
      status: result.call.escalationStatus === 'escalated' ? 'Escalated' : undefined,
    });
  }
  return result;
}

module.exports = {
  initiate,
  recordWebhook,
  statusFor,
  normalizePhone,
  setNowForTests,
  resetForTests,
};
