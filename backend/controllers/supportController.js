'use strict';

const store = require('../services/supportStore');
const { customerIdFrom } = require('../utils/request');
const { optionalCustomerId } = require('../middleware/customerAuth');
const callbackService = require('../services/callbackService');

const supportController = {
  list: async (req, res) => {
    const role = req.query.role ? String(req.query.role) : undefined;
    res.json({ tickets: await store.list(customerIdFrom(req), { role }) });
  },

  create: async (req, res) => {
    const body = req.body || {};
    const verified = optionalCustomerId(req);
    const wantsCallback = body.requestCallback === true;
    if (wantsCallback && !verified) {
      return res.status(401).json({ error: 'Sign in to request a callback', code: 'auth_required' });
    }
    const customerId = verified || customerIdFrom(req);
    const out = await store.create(customerId, body);
    if (out.error) return res.status(out.code || 400).json({ error: out.error });
    const response = { ticket: out.ticket };
    if (wantsCallback) {
      try {
        const result = await callbackService.initiate({
          customerId,
          ticketId: out.ticket.id,
          orderId: out.ticket.orderId,
          kind: 'ai',
          consent: true,
        });
        response.callback = {
          state: result.ok ? 'initiating' : 'failed',
          code: result.ok ? null : result.code,
          message: result.ok
            ? 'Our support team will call you shortly'
            : 'Request saved — callback is unavailable right now',
        };
      } catch (_) {
        response.callback = {
          state: 'failed',
          code: 'callback_error',
          message: 'Request saved — callback is unavailable right now',
        };
      }
    }
    res.status(201).json(response);
  },

  update: async (req, res) => {
    const out = await store.setStatus(
      customerIdFrom(req),
      String(req.params.id || ''),
      String((req.body || {}).status || ''),
      { resolutionNotes: (req.body || {}).resolutionNotes },
    );
    if (out.error) return res.status(out.code || 400).json({ error: out.error });
    res.json({ ticket: out.ticket });
  },

  faqs: async (req, res) => {
    const role = String(req.query.role || 'customer');
    if (!['customer', 'restaurant', 'delivery'].includes(role)) {
      return res.status(400).json({ error: 'role must be customer, restaurant or delivery' });
    }
    res.json({ faqs: await store.listFaqs({ role }) });
  },

  config: async (_req, res) => {
    const env = (k) => String(process.env[k] || '').trim();
    res.json({
      config: {
        supportEmail: env('SUPPORT_EMAIL'),
        supportPhone: env('SUPPORT_PHONE'),
        supportWhatsapp: env('SUPPORT_WHATSAPP'),
        supportHours: env('SUPPORT_HOURS'),
        termsUrl: env('TERMS_URL'),
        privacyUrl: env('PRIVACY_URL'),
        updateUrl: env('UPDATE_URL'),
        latestVersionCode: env('LATEST_VERSION_CODE'),
      },
    });
  },
};

module.exports = supportController;
