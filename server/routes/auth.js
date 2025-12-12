const express = require('express');
const router = express.Router();
const { register, login, getGuides, getMe } = require('../controllers/authController');
const { protect } = require('../middleware/authMiddleware');

router.post('/register', register);
router.post('/login', login);
router.get('/guides', protect, getGuides);
router.get('/me', protect, getMe);

module.exports = router;
