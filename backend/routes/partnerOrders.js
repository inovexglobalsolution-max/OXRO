'use strict';

const express = require('express');
const { partnerAuth } = require('../utils/partnerAuth');
const partnerStore = require('../services/partnerStore');
const orderStore = require('../services/orderStore');
const analytics = require('../services/partnerAnalyticsService');

const router = express.Router();

const STAGE_STATUS = { 1: 'shipped', 2: 'outForDelivery', 3: 'delivered' };

function present(order) {
  const address = order.deliveryAddressSnapshot || {};
  return {
    id: order.id,
    orderId: order.id,
    createdAt: order.createdAt || order.date,
    status: order.status,
    paymentMethod: order.paymentMethod || null,
    customerName: address.name || address.fullName || null,
    customerPhone: address.phone || null,
    products: Array.isArray(order.products) ? order.products : [],
    bill: order.bill || null,
  };
}

async function findForPartner(req, res, next) {
  try {
    const partner = await partnerStore.getById(req.partner.sub);
    if (!partner) {
      res.status(404).json({ error: 'Partner account not found' });
      return null;
    }
    const orders = await analytics.forPartner(partner);
    const order = orders.find((entry) => String(entry.id) === String(req.params.id));
    if (!order) {
      res.status(404).json({ error: 'Order not found' });
      return null;
    }
    return order;
  } catch (err) {
    next(err);
    return null;
  }
}

async function changeStatus(req, res, next, status) {
  const order = await findForPartner(req, res, next);
  if (!order) return;
  const result = await orderStore.updateStatus(order.id, status);
  if (result.error) {
    res.status(result.code || 400).json({ error: result.error });
    return;
  }
  res.json({ order: present(result.order) });
}

router.get('/', partnerAuth, async (req, res, next) => {
  try {
    const partner = await partnerStore.getById(req.partner.sub);
    if (!partner) {
      res.status(404).json({ error: 'Partner account not found' });
      return;
    }
    const orders = await analytics.forPartner(partner);
    res.json({ orders: orders.map(present) });
  } catch (err) {
    next(err);
  }
});

router.get('/:id', partnerAuth, async (req, res, next) => {
  try {
    const order = await findForPartner(req, res, next);
    if (!order) return;
    res.json({ order: present(order) });
  } catch (err) {
    next(err);
  }
});

router.post('/:id/accept', partnerAuth, async (req, res, next) => {
  try {
    const order = await findForPartner(req, res, next);
    if (!order) return;
    if (order.status !== 'processing') {
      res.status(409).json({ error: 'Only new orders can be accepted' });
      return;
    }
    await changeStatus(req, res, next, 'shipped');
  } catch (err) {
    next(err);
  }
});

router.post('/:id/reject', partnerAuth, async (req, res, next) => {
  try {
    const order = await findForPartner(req, res, next);
    if (!order) return;
    if (order.status !== 'processing') {
      res.status(409).json({ error: 'Only new orders can be rejected' });
      return;
    }
    await changeStatus(req, res, next, 'cancelled');
  } catch (err) {
    next(err);
  }
});

router.post('/:id/stage', partnerAuth, async (req, res, next) => {
  try {
    const order = await findForPartner(req, res, next);
    if (!order) return;
    const stage = Number((req.body || {}).stage);
    const status = STAGE_STATUS[stage];
    if (!status) {
      res.status(400).json({ error: 'stage must be 1, 2 or 3' });
      return;
    }
    if (order.status === 'cancelled' || order.status === 'delivered') {
      res.status(409).json({ error: 'Order lifecycle is already finished' });
      return;
    }
    await changeStatus(req, res, next, status);
  } catch (err) {
    next(err);
  }
});

module.exports = router;
