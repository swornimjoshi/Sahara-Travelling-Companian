const express = require('express');
const router = express.Router();
const { createBooking, getMyBookings, getPendingBookings, updateBookingApproval } = require('../controllers/bookingController');
const { protect } = require('../middleware/authMiddleware');

router.post('/', protect, createBooking);
router.get('/my', protect, getMyBookings);
router.get('/pending', protect, getPendingBookings);
router.put('/:id/approval', protect, updateBookingApproval);

module.exports = router;
