'use strict';

const { optionalCustomerId } = require('../middleware/customerAuth');
const { customerIdFrom } = require('../utils/request');

function requireCustomer(req, res, next) {
  const fromToken = optionalCustomerId(req);
  const fromReq = customerIdFrom(req);
  const id = fromToken || (fromReq && fromReq !== 'guest' ? fromReq : null);
  // For local/offline safety keep guest only when explicitly provided; but prefer token.
  req.customerId = fromToken || fromReq || 'guest';
  if (!req.customerId) return res.status(401).json({ error: 'Sign in required', code: 'auth_required' });
  next();
}

module.exports = { requireCustomer };
