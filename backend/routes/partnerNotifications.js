'use strict';

const express = require('express');
const { requireCustomer } = require('../middleware/upiCustomer');
const partnerNotificationStore = require('../services/partnerNotificationStore');

const router = express.Router();

// minimal seller/partner poll endpoint (authenticated seller app can be added later).
router.get('/', requireCustomer, async (req, res) => {
  const restaurantId = String(req.query.restaurantId || '').trim();
  if (!restaurantId) return res.status(400).json({ error: 'restaurantId is required' });
  const rows = await partnerNotificationStore.listByRestaurant(restaurantId, { limit: Math.min(100, Number(req.query.limit) || 50) });
  return res.json({ notifications: rows });
});

module.exports = router;
