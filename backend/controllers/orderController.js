'use strict';

const store = require('../services/orderStore');
const { customerIdFrom } = require('../utils/request');

const orderController = {
  list: async (req, res) => {
    res.json({ orders: await store.listByCustomer(customerIdFrom(req)) });
  },

  get: async (req, res) => {
    const order = await store.get(req.params.id);
    if (!order) return res.status(404).json({ error: 'Order not found' });
    res.json({ order });
  },

  tracking: async (req, res) => {
    const steps = await store.trackingSteps(req.params.id);
    if (!steps) return res.status(404).json({ error: 'Order not found' });
    res.json({ steps });
  },

  cancel: async (req, res) => {
    const out = await store.cancel(req.params.id);
    if (out.error) return res.status(out.code || 400).json({ error: out.error });
    res.json({ order: out.order, duplicate: !!out.duplicate });
  },

  updateStatus: async (req, res) => {
    const raw = String((req.body || {}).status || '').trim();
    const aliases = {
      confirmed: 'processing',
      accepted: 'processing',
      preparing: 'shipped',
      prepared: 'shipped',
      ready: 'shipped',
      pickedup: 'outForDelivery',
      out_for_delivery: 'outForDelivery',
      'out-for-delivery': 'outForDelivery',
      delivered: 'delivered',
      cancelled: 'cancelled',
    };
    const key = raw.toLowerCase();
    const status = aliases[key] || raw;
    const allowed = [
      'processing',
      'shipped',
      'outForDelivery',
      'delivered',
      'cancelled',
    ];
    if (!allowed.includes(status)) {
      return res.status(400).json({ error: 'invalid_status' });
    }
    const out = await store.updateStatus(req.params.id, status);
    if (out.error) return res.status(out.code || 400).json({ error: out.error });
    res.json({ order: out.order });
  },
};

module.exports = orderController;
