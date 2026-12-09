'use strict';

const express = require('express');
const ctrl = require('../controllers/upiPaymentController');
const { requireCustomer } = require('../middleware/upiCustomer');

const router = express.Router();

router.post('/create', requireCustomer, ctrl.create);
router.get('/status/:txnid', requireCustomer, ctrl.status);
router.post('/webhook', ctrl.webhook); // mounted with raw body in index.js
router.get('/return', ctrl.returnPage);

module.exports = router;
