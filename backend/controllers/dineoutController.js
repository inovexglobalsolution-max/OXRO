'use strict';

const store = require('../services/dineoutStore');
const { customerIdFrom } = require('../utils/request');

const dineoutController = {
  list: async (req, res) => {
    res.json({ bookings: await store.list(customerIdFrom(req)) });
  },

  create: async (req, res) => {
    const out = await store.create(customerIdFrom(req), req.body || {});
    if (out.error) return res.status(out.code || 400).json({ error: out.error });
    res.status(201).json({ booking: out.booking, duplicate: !!out.duplicate });
  },

  /** Cancels a booking created via POST /bookings. Scoped to the customer. */
  cancel: async (req, res) => {
    const customerId = customerIdFrom(req);
    const id = String((req.params && req.params.id) || '').trim();
    if (!id) return res.status(400).json({ error: 'Booking id is required' });
    const out = await store.cancel(customerId, id);
    if (out.error) return res.status(out.code || 400).json({ error: out.error });
    res.status(200).json({ booking: out.booking, duplicate: !!out.duplicate });
  },
};

module.exports = dineoutController;
