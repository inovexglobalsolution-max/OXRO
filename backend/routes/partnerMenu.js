'use strict';

const express = require('express');
const { partnerAuth } = require('../utils/partnerAuth');
const partnerStore = require('../services/partnerStore');
const menuStore = require('../services/partnerMenuStore');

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

router.get('/', async (req, res, next) => {
  try {
    const record = await partner(req, res);
    if (!record) return;
    res.json({ items: await menuStore.list(record.id) });
  } catch (err) {
    next(err);
  }
});

router.post('/', async (req, res, next) => {
  try {
    const record = await partner(req, res);
    if (!record) return;
    const result = await menuStore.create(record.id, req.body || {});
    if (result.error) return res.status(result.code || 400).json({ error: result.error });
    res.status(201).json({ item: result.item });
  } catch (err) {
    next(err);
  }
});

router.put('/:id', async (req, res, next) => {
  try {
    const record = await partner(req, res);
    if (!record) return;
    const result = await menuStore.update(record.id, req.params.id, req.body || {});
    if (result.error) return res.status(result.code || 400).json({ error: result.error });
    res.json({ item: result.item });
  } catch (err) {
    next(err);
  }
});

router.patch('/:id/availability', async (req, res, next) => {
  try {
    const record = await partner(req, res);
    if (!record) return;
    const result = await menuStore.setAvailability(record.id, req.params.id, !!(req.body || {}).isAvailable);
    if (result.error) return res.status(result.code || 400).json({ error: result.error });
    res.json({ item: result.item });
  } catch (err) {
    next(err);
  }
});

router.delete('/:id', async (req, res, next) => {
  try {
    const record = await partner(req, res);
    if (!record) return;
    const result = await menuStore.remove(record.id, req.params.id);
    if (result.error) return res.status(result.code || 400).json({ error: result.error });
    res.json(result);
  } catch (err) {
    next(err);
  }
});

module.exports = router;
