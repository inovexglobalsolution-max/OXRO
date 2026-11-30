'use strict';

const callbackService = require('../services/callbackService');
const voiceStore = require('../services/voiceCallStore');
const { safeEqual } = require('../middleware/webhookAuth');

function publicCall(call) {
  return {
    id: call.id,
    status: call.status,
    attemptId: call.attemptId || null,
    outcome: call.outcome || null,
    callbackRequired: Boolean(call.callbackRequired),
    createdAt: call.createdAt,
    updatedAt: call.updatedAt,
  };
}

const voiceController = {
  start: async (req, res) => {
    const body = req.body || {};
    const kind = body.kind === 'human' ? 'human' : 'ai';
    const orderId = body.orderId ? String(body.orderId) : null;
    const ticketId = body.ticketId ? String(body.ticketId) : null;
    const result = await callbackService.initiate({
      customerId: req.customerId,
      orderId,
      ticketId,
      kind,
      consent: true,
    });
    if (!result.ok) {
      return res.status(callbackService.statusFor(result.code)).json({
        error: result.message,
        code: result.code,
      });
    }
    res.status(201).json({ call: publicCall(result.call) });
  },

  status: async (req, res) => {
    const call = await voiceStore.get(req.params.id, req.customerId);
    if (!call) return res.status(404).json({ error: 'Call not found', code: 'call_not_found' });
    res.json({ call: publicCall(call) });
  },

  webhook: async (req, res) => {
    const secret = process.env.SARVAM_WEBHOOK_SECRET || '';
    if (secret) {
      if (!require('../middleware/webhookAuth').verify(req.body, req.headers, secret)) {
        return res.status(400).json({ error: 'Invalid webhook signature', code: 'invalid_signature' });
      }
    } else if (process.env.NODE_ENV === 'production') {
      return res.status(403).json({ error: 'Webhook secret is not configured', code: 'webhook_not_configured' });
    }
    let payload = req.body;
    if (Buffer.isBuffer(payload)) {
      try {
        payload = JSON.parse(payload.toString('utf8'));
      } catch (_) {
        return res.status(400).json({ error: 'Invalid payload', code: 'invalid_payload' });
      }
    }
    if (!payload || typeof payload !== 'object') {
      return res.status(400).json({ error: 'Invalid payload', code: 'invalid_payload' });
    }
    await callbackService.recordWebhook(payload);
    res.json({ ok: true });
  },

  adminCalls: async (req, res) => {
    const expected = process.env.ADMIN_API_KEY || '';
    if (!expected) {
      return res.status(503).json({ error: 'Admin review is not configured', code: 'admin_not_configured' });
    }
    const provided = String(req.headers['x-admin-key'] || '');
    if (!provided || !safeEqual(expected, provided)) {
      return res.status(401).json({ error: 'Unauthorized', code: 'invalid_admin_key' });
    }
    const customerId = req.query.customerId ? String(req.query.customerId) : null;
    const limit = Math.min(100, Math.max(1, Number(req.query.limit) || 50));
    res.json({ calls: await voiceStore.list({ customerId, limit }) });
  },
};

module.exports = voiceController;
