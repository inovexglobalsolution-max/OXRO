'use strict';

const express = require('express');
const ctrl = require('../controllers/checkoutController');

const router = express.Router();

router.get('/gateway', ctrl.gatewayConfig);
router.get('/cards', ctrl.listCards);
router.post('/cards/tokenize', ctrl.tokenizeCard);
router.post('/quote', ctrl.quote);
router.post('/place', ctrl.place);
router.post('/verify', ctrl.verify);
router.post('/razorpay-order', ctrl.createRazorpayOrder);

module.exports = router;
