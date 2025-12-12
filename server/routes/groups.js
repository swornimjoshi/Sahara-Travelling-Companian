const express = require('express');
const router = express.Router();
const {
    createGroup,
    getGroupsByTrek,
    getGuideGroups,
    joinGroup,
    leaveGroup,
    getGroupById,
} = require('../controllers/groupController');
const { protect } = require('../middleware/authMiddleware');

router.post('/', protect, createGroup);
router.get('/trek/:trekId', protect, getGroupsByTrek);
router.get('/guide', protect, getGuideGroups);
router.post('/:groupId/join', protect, joinGroup);
router.post('/:groupId/leave', protect, leaveGroup);
router.get('/:groupId', protect, getGroupById);

module.exports = router;




