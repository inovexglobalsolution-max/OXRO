'use strict';

const express = require('express');
const jwt = require('jsonwebtoken');
const emailAuth = require('../services/emailAuth');
const googleAuth = require('../services/googleAuth');
const partnerStore = require('../services/partnerStore');
const { partnerAuth } = require('../utils/partnerAuth');

const router = express.Router();

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function _email(value) {
  const email = String(value || '').trim().toLowerCase();
  if (!EMAIL_RE.test(email)) {
    const err = new Error('Enter a valid email address');
    err.status = 400;
    err.code = 'invalid_email';
    throw err;
  }
  return email;
}

function _required(value, field) {
  const text = String(value || '').trim();
  if (!text) {
    const err = new Error(`${field} is required`);
    err.status = 400;
    err.code = 'missing_field';
    throw err;
  }
  return text;
}

function _issueToken(partner) {
  return jwt.sign(
    { sub: partner.id, email: partner.email, role: 'partner' },
    process.env.JWT_SECRET,
    { expiresIn: '30d' },
  );
}

function _partnerPayload(partner) {
  return partnerStore.publicPartner(partner);
}

function _fail(message, status, code) {
  const err = new Error(message);
  err.status = status;
  err.code = code;
  return err;
}

router.post('/register', async (req, res, next) => {
  try {
    const body = req.body || {};
    const email = _email(body.email);
    const name = _required(body.name, 'Full name');
    const restaurantName = _required(body.restaurantName, 'Restaurant name');
    const phone = _required(body.phone, 'Phone');
    const city = _required(body.city, 'City');

    const existing = await partnerStore.getByEmail(email);
    if (existing && existing.emailVerifiedAt) {
      throw _fail(
        'An account already exists for this email. Please log in.',
        409,
        'account_exists',
      );
    }
    if (!existing) {
      await partnerStore.create({ name, email, restaurantName, phone, city });
    }
    const sent = await emailAuth.sendOtp(email);
    res.status(201).json({ ...sent, accountExists: !!existing });
  } catch (err) {
    next(err);
  }
});

router.post('/login/send-otp', async (req, res, next) => {
  try {
    const email = _email((req.body || {}).email);
    const partner = await partnerStore.getByEmail(email);
    if (!partner) {
      throw _fail('No restaurant partner account for this email', 404, 'partner_not_found');
    }
    const sent = await emailAuth.sendOtp(email);
    res.json(sent);
  } catch (err) {
    next(err);
  }
});

router.post('/forgot-password', async (req, res, next) => {
  try {
    const email = _email((req.body || {}).email);
    const partner = await partnerStore.getByEmail(email);
    if (!partner) {
      throw _fail('No restaurant partner account for this email', 404, 'partner_not_found');
    }
    const sent = await emailAuth.sendOtp(email);
    res.json({ ...sent, message: 'Password reset code sent to your email.' });
  } catch (err) {
    next(err);
  }
});

router.post('/login/verify-otp', async (req, res, next) => {
  try {
    const body = req.body || {};
    const email = _email(body.email);
    const partner = await partnerStore.getByEmail(email);
    if (!partner) {
      throw _fail('No restaurant partner account for this email', 404, 'partner_not_found');
    }
    const result = await emailAuth.verifyOtp(email, body.token);
    const verified = await partnerStore.markVerified(email);
    const token = _issueToken(verified);
    res.json({
      ...result,
      token,
      partner: _partnerPayload(verified),
    });
  } catch (err) {
    next(err);
  }
});

router.post('/signup/verify-otp', async (req, res, next) => {
  try {
    const body = req.body || {};
    const email = _email(body.email);
    const partner = await partnerStore.getByEmail(email);
    if (!partner) {
      throw _fail('Registration not found for this email', 404, 'registration_not_found');
    }
    const result = await emailAuth.verifyOtp(email, body.token);
    await partnerStore.markVerified(email);
    res.json({
      ...result,
      verified: true,
      message: 'Account created successfully. Please log in.',
    });
  } catch (err) {
    next(err);
  }
});

router.post('/google', async (req, res, next) => {
  try {
    const result = await googleAuth.GoogleAuth((req.body || {}).idToken);
    const partner = await partnerStore.getByEmail(result.email);
    if (!partner) {
      return res.json({
        verified: true,
        email: result.email,
        name: result.name,
        needsSignup: true,
        prefill: { name: result.name, email: result.email },
      });
    }
    if (partner.status !== 'active') {
      throw _fail('This account is disabled', 403, 'account_disabled');
    }
    const verified = await partnerStore.markVerified(result.email);
    const token = _issueToken(verified);
    res.json({
      ...result,
      token,
      partner: _partnerPayload(verified),
    });
  } catch (err) {
    next(err);
  }
});

router.get('/me', partnerAuth, async (req, res, next) => {
  try {
    const partner = await partnerStore.getById(req.partner.sub);
    if (!partner) {
      throw _fail('Partner account not found', 404, 'partner_not_found');
    }
    if (partner.status !== 'active') {
      throw _fail('This account is disabled', 403, 'account_disabled');
    }
    res.json({ partner: _partnerPayload(partner) });
  } catch (err) {
    next(err);
  }
});

router.post('/logout', (req, res) => {
  res.json({ loggedOut: true });
});

module.exports = router;
