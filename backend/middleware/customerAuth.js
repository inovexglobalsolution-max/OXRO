'use strict';

const { verifyCustomerToken } = require('../utils/customerToken');

function bearerToken(req) {
  const header = String((req.headers && req.headers.authorization) || '');
  const match = /^Bearer\s+(.+)$/i.exec(header);
  return match ? match[1].trim() : null;
}

function customerAuth(req, res, next) {
  const token = bearerToken(req);
  const customerId = token ? verifyCustomerToken(token) : null;
  if (!customerId) {
    return res.status(401).json({
      error: 'Sign in to use voice support',
      code: 'auth_required',
    });
  }
  req.customerId = customerId;
  next();
}

function optionalCustomerId(req) {
  const token = bearerToken(req);
  return token ? verifyCustomerToken(token) : null;
}

module.exports = { customerAuth, optionalCustomerId };
