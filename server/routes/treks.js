const express = require('express');
const router = express.Router();
const { 
    getTreks, 
    createTrek, 
    getTrekById, 
    updateTrekStatus, 
    getTrekBookings,
    getPendingTreks,
    updateTrekApproval,
} = require('../controllers/trekController');
const { 
    requestGuide, 
    respondToRequest, 
    getGuideRequests 
} = require('../controllers/guideController');
const { protect, optionalAuth, authorize } = require('../middleware/authMiddleware');

// Public routes
router.get('/', optionalAuth, getTreks);
router.get('/:id', getTrekById);

// Protected routes
router.use(protect);

// Trek management
router.post('/', createTrek);
router.put('/:id/status', updateTrekStatus);
router.get('/:id/bookings', getTrekBookings);
router.get('/pending/list', authorize('admin'), getPendingTreks);
router.put('/:id/approval', authorize('admin'), updateTrekApproval);

// Guide assignment routes
router.post(
    '/:id/request-guide', 
    authorize('admin'), 
    requestGuide
);

router.put(
    '/:id/respond-request', 
    authorize('guide'), 
    respondToRequest
);

router.get(
    '/guide/requests', 
    authorize('guide'), 
    getGuideRequests
);

module.exports = router;
