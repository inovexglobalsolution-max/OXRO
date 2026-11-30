'use strict';

const store = require('../services/profileStore');
const { customerIdFrom } = require('../utils/request');
const { optionalCustomerId } = require('../middleware/customerAuth');

const profileController = {
  get: async (req, res) => {
    const customerId = customerIdFrom(req);
    res.json({ profile: await store.get(customerId) });
  },

  put: async (req, res) => {
    const body = req.body || {};
    const customerId = optionalCustomerId(req) || customerIdFrom(req);
    const { name, email, phone } = body;
    const profile = await store.upsert(customerId, { name, email, phone });
    if (typeof email === 'string' && email.includes('@')) {
      const emailCustomerId = `cust-${email.trim().toLowerCase()}`;
      if (emailCustomerId !== customerId) {
        await store.upsert(emailCustomerId, { name, email, phone });
      }
    }
    res.json({ profile });
  },

  premium: async (req, res) => {
    res.json(await store.getPremium(customerIdFrom(req)));
  },

  joinPremium: async (req, res) => {
    res.json(await store.joinPremium(customerIdFrom(req)));
  },

  cancelPremium: async (req, res) => {
    res.json(await store.cancelPremium(customerIdFrom(req)));
  },

  preferences: async (req, res) => {
    res.json(await store.getPreferences(customerIdFrom(req)));
  },

  setPreferences: async (req, res) => {
    res.json(await store.setPreferences(customerIdFrom(req), req.body || {}));
  },
};

module.exports = profileController;
