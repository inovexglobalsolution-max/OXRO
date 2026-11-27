'use strict';

const express = require('express');
const router = express.Router();
const ctrl = require('../controllers/orderRatingController');

router.get('/', ctrl.list);
router.post('/', ctrl.upsert);
router.post('/photos', ctrl.uploadPhoto);

module.exports = router;
