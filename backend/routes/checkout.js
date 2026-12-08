'use strict';

const express = require('express');
const ctrl = require('../controllers/checkoutController');

const router = express.Router();

router.get('/gateway', ctrl.gatewayConfig);
router.get('/cards', ctrl.listCards);
router.post('/cards/sync', ctrl.syncCards);
router.post('/cards/registration-order', ctrl.createCardRegistrationOrder);
router.post('/cards/verify-registration', ctrl.verifyCardRegistration);
router.post('/razorpay-customer', ctrl.razorpayCustomer);
router.patch('/cards/:id/default', ctrl.setDefaultCard);
router.post('/cards/:id/default', ctrl.setDefaultCard);
router.patch('/cards/:id', ctrl.updateCard);
router.post('/cards/:id', ctrl.updateCard);
router.delete('/cards/:id', ctrl.deleteCard);
router.post('/quote', ctrl.quote);
router.post('/place', ctrl.place);
router.post('/verify', ctrl.verify);
router.post('/razorpay-order', ctrl.createRazorpayOrder);
router.post('/razorpay-webhook', express.raw({ type: '*/*' }), ctrl.razorpayWebhook);

module.exports = router;
