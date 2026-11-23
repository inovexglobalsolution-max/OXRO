'use strict';

const store = require('../services/offerStore');
const partnerStore = require('../services/partnerStore');

function fail(res, status, code, message) {
  return res.status(status).json({ error: { code, message } });
}

const offerController = {
  list: async (req, res, next) => {
    try {
      const customerId = String(req.query.customerId || '').trim();
      const offers = await store.listActive(customerId);
      res.json({ offers });
    } catch (err) {
      next(err);
    }
  },

  unreadCount: async (req, res, next) => {
    try {
      const customerId = String(req.query.customerId || '').trim();
      res.json({ unreadCount: await store.unreadCount(customerId) });
    } catch (err) {
      next(err);
    }
  },

  markSeen: async (req, res, next) => {
    try {
      const body = req.body || {};
      const customerId = String(body.customerId || '').trim();
      if (!customerId) return fail(res, 400, 'missing_field', 'customerId is required');
      const result = await store.markSeen(customerId, body.offerIds);
      if (result.error) return fail(res, result.code || 400, 'invalid_request', result.error);
      res.json(result);
    } catch (err) {
      next(err);
    }
  },

  createPartnerOffer: async (req, res, next) => {
    try {
      const partner = await partnerStore.getById(req.partner.sub);
      if (!partner) return fail(res, 404, 'partner_not_found', 'Partner account not found');
      if (partner.status !== 'active') {
        return fail(res, 403, 'account_disabled', 'This account is disabled');
      }
      const result = await store.create(
        partner.id,
        partner.restaurantName,
        req.body || {},
      );
      if (result.error) {
        return fail(res, result.code || 400, 'invalid_offer', result.error);
      }
      res.status(201).json({ offer: result.offer });
    } catch (err) {
      next(err);
    }
  },

  listPartnerOffers: async (req, res, next) => {
    try {
      res.json({ offers: await store.listByPartner(req.partner.sub) });
    } catch (err) {
      next(err);
    }
  },

  updatePartnerOffer: async (req, res, next) => {
    try {
      const result = await store.update(
        req.partner.sub,
        req.params.id,
        req.body || {},
      );
      if (result.error) {
        return fail(res, result.code || 400, 'invalid_offer', result.error);
      }
      res.json({ offer: result.offer });
    } catch (err) {
      next(err);
    }
  },
};

module.exports = offerController;
