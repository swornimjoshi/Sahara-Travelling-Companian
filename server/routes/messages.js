const express = require('express');
const router = express.Router();
const { getMessages, sendMessage, getGroupMessages } = require('../controllers/messageController');
const { protect } = require('../middleware/authMiddleware');

router.get('/group/:groupId', protect, getGroupMessages);
router.get('/:trekId', protect, getMessages);
router.post('/', protect, sendMessage);

module.exports = router;
