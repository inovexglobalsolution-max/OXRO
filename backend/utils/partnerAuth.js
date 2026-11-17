'use strict';

const jwt = require('jsonwebtoken');

function fail(res, status, code, message) {
  return res.status(status).json({ error: { code, message } });
}

/** Verifies a partner JWT. Attaches req.partner = { sub, email, role }. */
function partnerAuth(req, res, next) {
  const header = String(req.headers.authorization || '');
  const match = /^Bearer (.+)$/.exec(header.trim());
  if (!match) {
    return fail(res, 401, 'UNAUTHENTICATED', 'Missing partner token');
  }
  try {
    const payload = jwt.verify(match[1], process.env.JWT_SECRET);
    if (!payload || payload.role !== 'partner') {
      throw new Error('wrong role');
    }
    req.partner = payload;
    return next();
  } catch (_) {
    return fail(res, 401, 'UNAUTHENTICATED', 'Invalid or expired partner token');
  }
}

module.exports = { partnerAuth };
