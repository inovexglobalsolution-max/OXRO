'use strict';

const express = require('express');
const router = express.Router();
const ctrl = require('../controllers/dineoutController');

router.get('/bookings', ctrl.list);
router.post('/bookings', ctrl.create);
router.post('/bookings/:id/cancel', ctrl.cancel);

module.exports = router;
