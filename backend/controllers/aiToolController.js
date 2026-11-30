'use strict';

const supportStore = require('../services/supportStore');
const profileStore = require('../services/profileStore');
const orderStore = require('../services/orderStore');
const { maskPhone } = require('../services/voiceCallStore');

const CUSTOMER_ID_RE = /^[A-Za-z0-9._:-]{1,128}$/;

function customerIdOf(req) {
  const raw = String((req.body && req.body.customerId) || (req.query && req.query.customerId) || '');
  return CUSTOMER_ID_RE.test(raw) ? raw : null;
}

function invalid(res) {
  return res.status(400).json({ error: 'Invalid customer id', code: 'invalid_customer_id' });
}

function publicTicket(ticket) {
  return {
    id: ticket.id,
    status: ticket.status,
    categoryId: ticket.categoryId,
    categoryLabel: ticket.categoryLabel,
    orderId: ticket.orderId || null,
    callbackState: ticket.callbackState || 'none',
    createdAt: ticket.createdAt,
  };
}

const aiToolController = {
  customer: async (req, res) => {
    const customerId = customerIdOf(req);
    if (!customerId) return invalid(res);
    const profile = await profileStore.get(customerId);
    if (!profile) return res.status(404).json({ error: 'Customer not found', code: 'customer_not_found' });
    res.json({
      customer: {
        customerId,
        name: profile.name || '',
        phoneMasked: maskPhone(profile.phone),
      },
    });
  },

  order: async (req, res) => {
    const customerId = customerIdOf(req);
    if (!customerId) return invalid(res);
    const order = await orderStore.get(String(req.params.id || ''));
    if (!order || order.customerId !== customerId) {
      return res.status(404).json({ error: 'Order not found', code: 'order_not_found' });
    }
    res.json({
      order: {
        id: order.id,
        status: order.status,
        date: order.date,
        createdAt: order.createdAt,
        restaurantName: order.restaurantName || null,
        items: Array.isArray(order.products)
          ? order.products.map((p) => ({ name: p.name, quantity: p.quantity }))
          : [],
        paymentStatus: order.paymentStatus || null,
        paymentMethod: order.paymentMethod || null,
        total: order.bill && order.bill.total !== undefined ? order.bill.total : null,
        deliveredAt: order.deliveredAt || null,
      },
    });
  },

  createComplaint: async (req, res) => {
    const body = req.body || {};
    const customerId = customerIdOf(req);
    if (!customerId) return invalid(res);
    const categoryId = String(body.categoryId || '').trim();
    if (!categoryId) return res.status(400).json({ error: 'categoryId is required', code: 'invalid_category' });
    const orderId = body.orderId ? String(body.orderId) : null;
    if (orderId) {
      const order = await orderStore.get(orderId);
      if (!order || order.customerId !== customerId) {
        return res.status(404).json({ error: 'Order not found', code: 'order_not_found' });
      }
    }
    const out = await supportStore.create(customerId, {
      source: orderId ? 'order' : 'bag',
      categoryId,
      categoryLabel: String(body.categoryLabel || 'Other'),
      orderId,
      note: String(body.note || '').slice(0, 500),
      requestCallback: body.requestCallback === true,
    });
    if (out.error) return res.status(out.code || 400).json({ error: out.error });
    res.status(201).json({ ticket: publicTicket(out.ticket) });
  },

  updateComplaint: async (req, res) => {
    const body = req.body || {};
    const customerId = customerIdOf(req);
    if (!customerId) return invalid(res);
    const status = String(body.status || '');
    if (!status) return res.status(400).json({ error: 'status is required', code: 'invalid_status' });
    const out = await supportStore.setStatus(customerId, String(req.params.id || ''), status, {
      resolutionNotes: body.resolutionNotes,
    });
    if (out.error) return res.status(out.code || 400).json({ error: out.error });
    res.json({ ticket: publicTicket(out.ticket) });
  },
};

module.exports = aiToolController;
