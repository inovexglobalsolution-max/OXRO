'use strict';

const express = require('express');
const router = express.Router();
const ctrl = require('../controllers/voiceController');
const { customerAuth } = require('../middleware/customerAuth');

router.post('/call', customerAuth, ctrl.start);
router.get('/calls/:id', customerAuth, ctrl.status);
router.get('/admin/calls', ctrl.adminCalls);
router.post('/webhook', ctrl.webhook);

module.exports = router;
