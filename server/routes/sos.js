const express = require('express');
const router = express.Router();
const { sendSOS, getSOSAlerts } = require('../controllers/sosController');
const { protect } = require('../middleware/authMiddleware');

router.post('/', protect, sendSOS);
router.get('/', protect, getSOSAlerts);

module.exports = router;
