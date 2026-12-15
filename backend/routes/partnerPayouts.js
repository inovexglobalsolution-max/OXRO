'use strict';
const express = require('express');
const router = express.Router();
const { partnerAuth } = require('../utils/partnerAuth');
const partnerStore = require('../services/partnerStore');

function isPlainObject(v){ return Boolean(v) && typeof v==='object' && !Array.isArray(v); }
function clean(v,max=200){ return typeof v==='string'?v.trim().slice(0,max):''; }
function safeEqual(expected, provided){ if(typeof expected!=='string'||typeof provided!=='string') return false; const a=Buffer.from(expected),b=Buffer.from(provided); if(a.length!==b.length) return false; try{return require('crypto').timingSafeEqual(a,b);}catch(_){return false;} }
function normalize(p){
  const src = isPlainObject(p)?p:{};
  return {
    id: clean(src.id || ('payout_' + Date.now() + '_' + Math.random().toString(36).slice(2,8)), 80),
    amountPaise: Number.isFinite(Number(src.amountPaise)) ? Math.max(0, Math.round(Number(src.amountPaise))) : Math.max(0, Math.round(Number(src.amount||0) * 100)),
    utr: clean(src.utr, 80),
    status: clean(src.status || 'settled', 30) || 'settled',
    period: clean(src.period, 80),
    settledAt: clean(src.settledAt || src.date || new Date().toISOString(), 60),
    note: clean(src.note, 200),
  };
}

router.get('/payouts', partnerAuth, async (req, res) => {
  try {
    const partnerId = req.partner.partnerId || req.partner.sub;
    const record = await partnerStore.getById(partnerId);
    if (!record) return res.status(404).json({ error: 'Partner account not found' });
    const profile = isPlainObject(record.profile) ? record.profile : {};
    const payouts = Array.isArray(profile.payouts) ? profile.payouts.map(normalize) : [];
    payouts.sort((a,b)=>String(b.settledAt).localeCompare(String(a.settledAt)));
    return res.json({ payouts });
  } catch (e) { console.error('[PARTNER_PAYOUTS] get error:', e); return res.status(500).json({ error: 'Internal server error' }); }
});

router.post('/payouts', async (req, res) => {
  try {
    const expected = process.env.ADMIN_API_KEY || '';
    if (!expected) return res.status(503).json({ error: 'Admin payout seeding is not configured', code: 'admin_not_configured' });
    const provided = String(req.headers['x-admin-key'] || '');
    if (!provided || !safeEqual(expected, provided)) return res.status(401).json({ error: 'Unauthorized', code: 'invalid_admin_key' });
    const body = isPlainObject(req.body) ? req.body : {};
    const partnerId = clean(body.partnerId || req.query.partnerId, 120);
    if (!partnerId) return res.status(400).json({ error: 'partnerId is required' });
    const record = await partnerStore.getById(partnerId);
    if (!record) return res.status(404).json({ error: 'Partner account not found' });
    const profile = isPlainObject(record.profile) ? { ...record.profile } : {};
    const payouts = Array.isArray(profile.payouts) ? profile.payouts.map(normalize) : [];
    const payout = normalize(body.payout && isPlainObject(body.payout) ? body.payout : body);
    payouts.unshift(payout);
    profile.payouts = payouts.slice(0, 200);
    await partnerStore.updateProfile(partnerId, { profile });
    return res.status(201).json({ payout, payouts: profile.payouts });
  } catch (e) { console.error('[PARTNER_PAYOUTS] post error:', e); return res.status(500).json({ error: 'Internal server error' }); }
});

module.exports = router;
