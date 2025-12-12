const Group = require('../models/Group');
const Trek = require('../models/Trek');
const User = require('../models/User');

// @desc    Create a group for a trek (Guide only)
// @route   POST /api/groups
// @access  Private (Guide)
exports.createGroup = async (req, res) => {
    const { name, trekId, maxMembers } = req.body;

    try {
        // Check if trek exists and guide is assigned to it
        const trek = await Trek.findById(trekId);
        if (!trek) {
            return res.status(404).json({ message: 'Trek not found' });
        }

        // Check if user is a guide and is assigned to this trek
        if (req.user.role !== 'guide' && req.user.role !== 'admin') {
            return res.status(403).json({ message: 'Only guides can create groups' });
        }

        if (trek.guide && trek.guide.toString() !== req.user.id.toString()) {
            return res.status(403).json({ message: 'You are not assigned to this trek' });
        }

        // Create group
        const group = await Group.create({
            name,
            trek: trekId,
            guide: req.user.id,
            maxMembers: maxMembers || trek.maxMembers,
            members: [req.user.id], // Guide is automatically a member
        });

        const populatedGroup = await Group.findById(group._id)
            .populate('trek', 'title')
            .populate('guide', 'username email')
            .populate('members', 'username email');

        res.status(201).json(populatedGroup);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Get all groups for a trek
// @route   GET /api/groups/trek/:trekId
// @access  Private
exports.getGroupsByTrek = async (req, res) => {
    try {
        const Trek = require('../models/Trek');
        const Booking = require('../models/Booking');
        
        const trek = await Trek.findById(req.params.trekId);
        if (!trek) {
            return res.status(404).json({ message: 'Trek not found' });
        }

        // For non-guide users, check if they have an approved booking
        const isGuide = trek.guide && trek.guide.toString() === req.user.id.toString();
        if (!isGuide && req.user.role !== 'admin') {
            const hasApprovedBooking = await Booking.findOne({
                trek: req.params.trekId,
                user: req.user.id,
                adminApproval: 'approved',
                status: 'confirmed',
            });

            if (!hasApprovedBooking) {
                return res.status(403).json({ message: 'You must have an approved booking to view groups for this trek.' });
            }
        }

        const groups = await Group.find({ trek: req.params.trekId })
            .populate('trek', 'title')
            .populate('guide', 'username email')
            .populate('members', 'username email')
            .sort({ createdAt: -1 });

        res.json(groups);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Get groups for a guide
// @route   GET /api/groups/guide
// @access  Private (Guide)
exports.getGuideGroups = async (req, res) => {
    try {
        if (req.user.role !== 'guide' && req.user.role !== 'admin') {
            return res.status(403).json({ message: 'Only guides can access this' });
        }

        const groups = await Group.find({ guide: req.user.id })
            .populate('trek', 'title description locationStart locationEnd cost')
            .populate('guide', 'username email')
            .populate('members', 'username email')
            .sort({ createdAt: -1 });

        res.json(groups);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Join a group
// @route   POST /api/groups/:groupId/join
// @access  Private
exports.joinGroup = async (req, res) => {
    try {
        const group = await Group.findById(req.params.groupId);
        if (!group) {
            return res.status(404).json({ message: 'Group not found' });
        }

        // Check if user has an approved booking for this trek
        const Booking = require('../models/Booking');
        const hasApprovedBooking = await Booking.findOne({
            trek: group.trek,
            user: req.user.id,
            adminApproval: 'approved',
            status: 'confirmed',
        });

        if (!hasApprovedBooking) {
            return res.status(403).json({ message: 'You must have an approved booking to join this group. Please wait for your booking request to be approved by the guide or admin.' });
        }

        // Check if group is full
        if (group.members.length >= group.maxMembers) {
            return res.status(400).json({ message: 'Group is full' });
        }

        // Check if user is already a member
        if (group.members.includes(req.user.id)) {
            return res.status(400).json({ message: 'You are already a member of this group' });
        }

        // Add user to group
        group.members.push(req.user.id);
        
        // Update status if full
        if (group.members.length >= group.maxMembers) {
            group.status = 'full';
        }

        await group.save();

        const populatedGroup = await Group.findById(group._id)
            .populate('trek', 'title')
            .populate('guide', 'username email')
            .populate('members', 'username email');

        res.json(populatedGroup);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Leave a group
// @route   POST /api/groups/:groupId/leave
// @access  Private
exports.leaveGroup = async (req, res) => {
    try {
        const group = await Group.findById(req.params.groupId);
        if (!group) {
            return res.status(404).json({ message: 'Group not found' });
        }

        // Guide cannot leave their own group
        if (group.guide.toString() === req.user.id.toString()) {
            return res.status(400).json({ message: 'Guide cannot leave their own group' });
        }

        // Remove user from group
        group.members = group.members.filter(
            memberId => memberId.toString() !== req.user.id.toString()
        );

        // Update status if not full anymore
        if (group.status === 'full' && group.members.length < group.maxMembers) {
            group.status = 'open';
        }

        await group.save();

        res.json({ message: 'Left group successfully' });
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Get group by ID
// @route   GET /api/groups/:groupId
// @access  Private
exports.getGroupById = async (req, res) => {
    try {
        const group = await Group.findById(req.params.groupId)
            .populate('trek', 'title description locationStart locationEnd cost')
            .populate('guide', 'username email')
            .populate('members', 'username email');

        if (!group) {
            return res.status(404).json({ message: 'Group not found' });
        }

        res.json(group);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};




