'use strict';

const express = require('express');
const router = express.Router();
const ctrl = require('../controllers/aiToolController');
const { aiToolAuth } = require('../middleware/aiToolAuth');

router.use(aiToolAuth);
router.get('/customer', ctrl.customer);
router.get('/order/:id', ctrl.order);
router.post('/complaint', ctrl.createComplaint);
router.patch('/complaint/:id', ctrl.updateComplaint);

module.exports = router;
