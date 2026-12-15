'use strict';

const express = require('express');
const { partnerAuth } = require('../utils/partnerAuth');
const partnerStore = require('../services/partnerStore');
const analytics = require('../services/partnerAnalyticsService');

const router = express.Router();

async function loadPartner(req, res, next) {
  try {
    const partner = await partnerStore.getById(req.partner.sub);
    if (!partner) {
      res.status(404).json({ error: 'Partner account not found' });
      return null;
    }
    return partner;
  } catch (err) {
    next(err);
    return null;
  }
}

router.get('/dashboard/home', partnerAuth, async (req, res, next) => {
  try {
    const partner = await loadPartner(req, res, next);
    if (!partner) return;
    const orders = await analytics.forPartner(partner);
    const rating = await analytics.ratingFor(partner);
    res.json(analytics.dashboard(orders, rating));
  } catch (err) {
    next(err);
  }
});

router.get('/analytics', partnerAuth, async (req, res, next) => {
  try {
    const partner = await loadPartner(req, res, next);
    if (!partner) return;
    const range = String(req.query.range || 'd7');
    const orders = await analytics.forPartner(partner);
    res.json(analytics.analyticsData(orders, range));
  } catch (err) {
    next(err);
  }
});

router.get('/orders/live', partnerAuth, async (req, res, next) => {
  try {
    const partner = await loadPartner(req, res, next);
    if (!partner) return;
    const orders = await analytics.forPartner(partner);
    res.json({ order: analytics.liveOrder(orders) });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
