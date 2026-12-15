'use strict';

const express = require('express');
const { partnerAuth } = require('../utils/partnerAuth');
const partnerStore = require('../services/partnerStore');
const openStatusStore = require('../services/partnerOpenStatusStore');

const router = express.Router();
router.use(partnerAuth);

async function partner(req, res) {
  const record = await partnerStore.getById(req.partner.sub);
  if (!record) {
    res.status(404).json({ error: 'Partner account not found' });
    return null;
  }
  return record;
}

router.get('/open-status', async (req, res, next) => {
  try {
    const record = await partner(req, res);
    if (!record) return;
    res.json({ isOpen: await openStatusStore.get(record.id) });
  } catch (err) {
    next(err);
  }
});

router.patch('/open-status', async (req, res, next) => {
  try {
    const record = await partner(req, res);
    if (!record) return;
    const raw = (req.body || {}).isOpen;
    if (typeof raw !== 'boolean') {
      res.status(400).json({ error: 'isOpen must be a boolean' });
      return;
    }
    res.json({ isOpen: await openStatusStore.set(record.id, raw) });
  } catch (err) {
    next(err);
  }
});


router.patch('/profile', async (req, res, next) => {
  try {
    const record = await partner(req, res);
    if (!record) return;
    const b = req.body || {};
    const pick = (v) => (typeof v === 'string' ? v.trim().slice(0, 200) : undefined);
    const patch = {};
    if (pick(b.name)) patch.name = pick(b.name);
    if (pick(b.restaurantName)) patch.restaurantName = pick(b.restaurantName);
    if (pick(b.phone)) patch.phone = pick(b.phone);
    if (pick(b.city)) patch.city = pick(b.city);
    const profile = (record.profile && typeof record.profile === 'object') ? { ...record.profile } : {};
    for (const k of ['category', 'timings', 'cuisines', 'address', 'upiId', 'settingsSettlementCycle', 'profileAvatarBase64', 'profileCoverBase64']) {
      if (typeof b[k] === 'string') profile[k] = b[k].trim().slice(0, 200000);
    }
    patch.profile = profile;
    const updated = await partnerStore.updateProfile(record.id, patch);
    if (!updated) return res.status(404).json({ error: 'Partner account not found' });
    res.json({ partner: partnerStore.publicPartner(updated) });
  } catch (err) {
    next(err);
  }
});
module.exports = router;
