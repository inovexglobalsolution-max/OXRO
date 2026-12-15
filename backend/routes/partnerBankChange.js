'use strict';
const express = require('express');
const router = express.Router();
const { partnerAuth } = require('../utils/partnerAuth');
const partnerStore = require('../services/partnerStore');
const docs = require('../services/partnerDocumentStore');

function isPlainObject(v) { return Boolean(v) && typeof v === 'object' && !Array.isArray(v); }
function clean(v, max = 200) { return typeof v === 'string' ? v.trim().slice(0, max) : ''; }
function safeEqual(expected, provided) {
  if (typeof expected !== 'string' || typeof provided !== 'string') return false;
  const a = Buffer.from(expected); const b = Buffer.from(provided);
  if (a.length !== b.length) return false;
  try { return require('crypto').timingSafeEqual(a, b); } catch (_) { return false; }
}
function maskAccount(num) {
  const s = String(num || '').replace(/\D/g, '');
  if (!s) return '';
  return `**** **** ${s.slice(-4)}`;
}
function publicRequest(reqRow) {
  if (!isPlainObject(reqRow)) return null;
  const acc = String(reqRow.accountNumber || '');
  return { id: reqRow.id || null, status: reqRow.status || 'pending', accountHolder: reqRow.accountHolder || '', bankName: reqRow.bankName || '', accountMasked: maskAccount(acc), accountLast4: acc.slice(-4), accountType: reqRow.accountType || '', ifsc: reqRow.ifsc || '', branch: reqRow.branch || '', reason: reqRow.reason || '', proofFileName: reqRow.proofFileName || '', reviewNotes: reqRow.reviewNotes || '', submittedAt: reqRow.submittedAt || null, updatedAt: reqRow.updatedAt || null };
}
function publicActiveBank(profile) {
  const b = profile && isPlainObject(profile.bank) ? profile.bank : null;
  if (!b) return null;
  return { accountHolder: b.accountHolder || '', bankName: b.bankName || '', accountMasked: b.accountMasked || '', accountLast4: b.accountLast4 || '', accountType: b.accountType || '', ifsc: b.ifsc || '', branch: b.branch || '', updatedAt: b.updatedAt || null };
}

router.use(partnerAuth);

router.get('/bank-change', async (req, res) => {
  try {
    const partnerId = req.partner.partnerId || req.partner.sub;
    const record = await partnerStore.getById(partnerId);
    if (!record) return res.status(404).json({ error: 'Partner account not found' });
    const profile = isPlainObject(record.profile) ? record.profile : {};
    return res.json({ request: publicRequest(profile.bankChangeRequest), activeBank: publicActiveBank(profile) });
  } catch (e) { console.error('[PARTNER_BANK] get error:', e); return res.status(500).json({ error: 'Internal server error' }); }
});

router.post('/bank-change', async (req, res) => {
  try {
    const partnerId = req.partner.partnerId || req.partner.sub;
    const record = await partnerStore.getById(partnerId);
    if (!record) return res.status(404).json({ error: 'Partner account not found' });
    const b = isPlainObject(req.body) ? req.body : {};
    const accountHolder = clean(b.accountHolder, 120);
    const bankName = clean(b.bankName, 120);
    const accountNumber = clean(b.accountNumber, 30).replace(/\s+/g, '');
    const accountConfirm = clean(b.accountConfirm, 30).replace(/\s+/g, '');
    const accountType = clean(b.accountType, 40) || 'Current Account';
    const ifsc = clean(b.ifsc, 20).toUpperCase();
    const branch = clean(b.branch, 120);
    const reason = clean(b.reason, 500);
    const proof = isPlainObject(b.proof) ? b.proof : null;
    if (!accountHolder || !bankName || !accountNumber || !ifsc || !reason) return res.status(400).json({ error: 'accountHolder, bankName, accountNumber, ifsc and reason are required' });
    if (!/^\d{9,18}$/.test(accountNumber)) return res.status(400).json({ error: 'Account number must be 9-18 digits' });
    if (accountConfirm && accountConfirm !== accountNumber) return res.status(400).json({ error: 'Account numbers do not match' });
    if (!/^[A-Z]{4}0[A-Z0-9]{6}$/.test(ifsc)) return res.status(400).json({ error: 'Invalid IFSC code' });
    if (!proof) return res.status(400).json({ error: 'Cancelled cheque/passbook proof is required' });
    const uploaded = await docs.uploadAll(partnerId, { bank_change_proof: proof });
    if (uploaded.error) return res.status(uploaded.code || 400).json({ error: uploaded.error });
    const proofMeta = uploaded.uploaded.bank_change_proof || uploaded.uploaded.bankChangeProof || Object.values(uploaded.uploaded)[0];
    const now = new Date().toISOString();
    const requestRow = { id: `bcr_${Date.now()}_${Math.random().toString(36).slice(2,8)}`, status: 'pending', accountHolder, bankName, accountNumber, accountType, ifsc, branch, reason, proofPath: proofMeta ? proofMeta.path : null, proofFileName: proofMeta ? proofMeta.fileName : (proof.fileName || ''), reviewNotes: '', submittedAt: now, updatedAt: now };
    const profile = isPlainObject(record.profile) ? { ...record.profile } : {};
    profile.bankChangeRequest = requestRow;
    await partnerStore.updateProfile(partnerId, { profile });
    return res.status(201).json({ request: publicRequest(requestRow) });
  } catch (e) { console.error('[PARTNER_BANK] submit error:', e); return res.status(500).json({ error: 'Internal server error' }); }
});

router.patch('/bank-change/status', async (req, res) => {
  try {
    const expected = process.env.ADMIN_API_KEY || '';
    if (!expected) return res.status(503).json({ error: 'Admin review is not configured', code: 'admin_not_configured' });
    const provided = String(req.headers['x-admin-key'] || '');
    if (!provided || !safeEqual(expected, provided)) return res.status(401).json({ error: 'Unauthorized', code: 'invalid_admin_key' });
    const body = isPlainObject(req.body) ? req.body : {};
    const partnerId = clean(body.partnerId || req.query.partnerId, 120);
    const status = clean(body.status, 40);
    const reviewNotes = clean(body.reviewNotes, 500);
    if (!partnerId) return res.status(400).json({ error: 'partnerId is required' });
    if (!['pending','approved','rejected'].includes(status)) return res.status(400).json({ error: 'Invalid status' });
    const record = await partnerStore.getById(partnerId);
    if (!record) return res.status(404).json({ error: 'Partner account not found' });
    const profile = isPlainObject(record.profile) ? { ...record.profile } : {};
    const reqRow = isPlainObject(profile.bankChangeRequest) ? { ...profile.bankChangeRequest } : null;
    if (!reqRow) return res.status(404).json({ error: 'Bank change request not found' });
    reqRow.status = status; reqRow.reviewNotes = reviewNotes; reqRow.updatedAt = new Date().toISOString();
    profile.bankChangeRequest = reqRow;
    if (status === 'approved') {
      profile.bank = { accountHolder: reqRow.accountHolder || '', bankName: reqRow.bankName || '', accountMasked: maskAccount(reqRow.accountNumber), accountLast4: String(reqRow.accountNumber || '').slice(-4), accountType: reqRow.accountType || '', ifsc: reqRow.ifsc || '', branch: reqRow.branch || '', updatedAt: reqRow.updatedAt };
    }
    await partnerStore.updateProfile(partnerId, { profile });
    return res.json({ request: publicRequest(reqRow), activeBank: publicActiveBank(profile) });
  } catch (e) { console.error('[PARTNER_BANK] status error:', e); return res.status(500).json({ error: 'Internal server error' }); }
});

module.exports = router;
