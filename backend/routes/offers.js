'use strict';

const express = require('express');
const router = express.Router();
const ctrl = require('../controllers/offerController');

router.get('/', ctrl.list);
router.get('/unread-count', ctrl.unreadCount);
router.post('/seen', ctrl.markSeen);

module.exports = router;
