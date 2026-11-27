'use strict';

const store = require('../services/orderReviewStore');
const { customerIdFrom } = require('../utils/request');

const orderRatingController = {
  list: async (req, res) => {
    res.json({ ratings: await store.list(customerIdFrom(req)) });
  },

  upsert: async (req, res) => {
    const out = await store.upsert(customerIdFrom(req), req.body || {});
    if (out.error) return res.status(out.code || 400).json({ error: out.error });
    res.status(201).json({ rating: out.rating });
  },

  uploadPhoto: async (req, res) => {
    const out = await store.uploadPhoto(customerIdFrom(req), req.body || {});
    if (out.error) return res.status(out.code || 400).json({ error: out.error });
    res.status(201).json({ path: out.path });
  },
};

module.exports = orderRatingController;
