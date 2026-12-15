'use strict';

const express = require('express');
const { partnerAuth } = require('../utils/partnerAuth');
const partnerStore = require('../services/partnerStore');
const catalogStore = require('../services/catalogStore');
const partnerNotificationStore = require('../services/partnerNotificationStore');

const router = express.Router();
router.use(partnerAuth);

function norm(v) {
  return String(v || '').trim().toLowerCase();
}

async function allowedRestaurantIds(req, res) {
  const record = await partnerStore.getById(req.partner.sub);
  if (!record) {
    res.status(404).json({ error: { code: 'NOT_FOUND', message: 'Partner account not found' } });
    return null;
  }
  const ids = new Set();
  const explicit = String(req.query.restaurantId || record.restaurantId || '').trim();
  if (explicit) ids.add(explicit);
  const name = norm(record.restaurantName);
  if (name) {
    const restaurants = await catalogStore.asyncListRestaurants();
    for (const r of restaurants) {
      if (norm(r.name) === name && r.id) ids.add(String(r.id));
    }
  }
  return [...ids];
}

router.get('/', async (req, res, next) => {
  try {
    const ids = await allowedRestaurantIds(req, res);
    if (!ids) return;
    const limit = Math.min(100, Number(req.query.limit) || 50);
    const notifications = await partnerNotificationStore.listByRestaurants(ids, { limit });
    return res.json({ notifications, unreadCount: notifications.filter((n) => !n.read_at).length });
  } catch (e) {
    next(e);
  }
});

router.patch('/:id/read', async (req, res, next) => {
  try {
    const ids = await allowedRestaurantIds(req, res);
    if (!ids) return;
    const notification = await partnerNotificationStore.markRead(req.params.id, ids);
    if (!notification) return res.status(404).json({ error: { code: 'NOT_FOUND', message: 'Notification not found' } });
    return res.json({ notification });
  } catch (e) {
    next(e);
  }
});

router.patch('/read-all', async (req, res, next) => {
  try {
    const ids = await allowedRestaurantIds(req, res);
    if (!ids) return;
    const updated = await partnerNotificationStore.markAllRead(ids);
    return res.json({ updated });
  } catch (e) {
    next(e);
  }
});

module.exports = router;
