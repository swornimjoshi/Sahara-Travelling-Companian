const Message = require('../models/Message');
const Group = require('../models/Group');

// @desc    Get messages for a group
// @route   GET /api/messages/group/:groupId
// @access  Private
exports.getGroupMessages = async (req, res) => {
    try {
        const group = await Group.findById(req.params.groupId);
        if (!group) {
            return res.status(404).json({ message: 'Group not found' });
        }

        // Check if user is a member of the group
        const isMember = group.members.some(
            memberId => memberId.toString() === req.user.id.toString()
        );
        const isGuide = group.guide.toString() === req.user.id.toString();

        if (!isMember && !isGuide) {
            return res.status(403).json({ message: 'You are not a member of this group' });
        }

        // Verify user has approved booking for group treks
        if (!isGuide) {
            const Booking = require('../models/Booking');
            const hasApprovedBooking = await Booking.findOne({
                trek: group.trek,
                user: req.user.id,
                adminApproval: 'approved',
                status: 'confirmed',
            });

            if (!hasApprovedBooking) {
                return res.status(403).json({ message: 'Your booking must be approved before you can view messages from this group.' });
            }
        }

        const messages = await Message.find({ group: req.params.groupId })
            .populate('sender', 'username role')
            .sort({ createdAt: 1 });
        res.json(messages);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Get messages for a trek (backward compatibility or solo trek)
// @route   GET /api/messages/:trekId
// @access  Private
exports.getMessages = async (req, res) => {
    try {
        const Trek = require('../models/Trek');
        const Booking = require('../models/Booking');
        
        const trek = await Trek.findById(req.params.trekId);
        if (!trek) {
            return res.status(404).json({ message: 'Trek not found' });
        }

        // For solo treks, check if user is the guide or has an approved booking
        if (trek.trekType === 'solo') {
            const isGuide = trek.guide && trek.guide.toString() === req.user.id.toString();
            const hasApprovedBooking = await Booking.findOne({
                trek: req.params.trekId,
                user: req.user.id,
                adminApproval: 'approved',
                status: 'confirmed',
            });

            if (!isGuide && !hasApprovedBooking) {
                return res.status(403).json({ message: 'You do not have access to this solo trek chat. Your booking must be approved first.' });
            }
        }

        // For group treks, check if user has an approved booking
        if (trek.trekType === 'group') {
            const isGuide = trek.guide && trek.guide.toString() === req.user.id.toString();
            if (!isGuide) {
                const hasApprovedBooking = await Booking.findOne({
                    trek: req.params.trekId,
                    user: req.user.id,
                    adminApproval: 'approved',
                    status: 'confirmed',
                });

                if (!hasApprovedBooking) {
                    return res.status(403).json({ message: 'You do not have access to this trek chat. Your booking must be approved first.' });
                }
            }
        }

        const messages = await Message.find({ trek: req.params.trekId })
            .populate('sender', 'username role')
            .sort({ createdAt: 1 });
        res.json(messages);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Send a message to a group
// @route   POST /api/messages
// @access  Private
exports.sendMessage = async (req, res) => {
    const { trekId, groupId, content, messageType } = req.body;

    try {
        let messageData = {
            sender: req.user.id,
            content,
            messageType: messageType || 'text',
        };

        // If groupId is provided, send to group
        if (groupId) {
            const group = await Group.findById(groupId);
            if (!group) {
                return res.status(404).json({ message: 'Group not found' });
            }

            // Check if user is a member
            const isMember = group.members.some(
                memberId => memberId.toString() === req.user.id.toString()
            );
            const isGuide = group.guide.toString() === req.user.id.toString();

            if (!isMember && !isGuide) {
                return res.status(403).json({ message: 'You are not a member of this group' });
            }

            // Verify user has approved booking for group treks
            if (!isGuide) {
                const Booking = require('../models/Booking');
                const hasApprovedBooking = await Booking.findOne({
                    trek: group.trek,
                    user: req.user.id,
                    adminApproval: 'approved',
                    status: 'confirmed',
                });

                if (!hasApprovedBooking) {
                    return res.status(403).json({ message: 'Your booking must be approved before you can send messages to this group.' });
                }
            }

            messageData.group = groupId;
            messageData.trek = group.trek;
        } else if (trekId) {
            // Send to trek (solo or regular)
            const Trek = require('../models/Trek');
            const Booking = require('../models/Booking');
            
            const trek = await Trek.findById(trekId);
            if (!trek) {
                return res.status(404).json({ message: 'Trek not found' });
            }

            // For solo treks, verify access with approved booking
            if (trek.trekType === 'solo') {
                const isGuide = trek.guide && trek.guide.toString() === req.user.id.toString();
                if (!isGuide) {
                    const hasApprovedBooking = await Booking.findOne({
                        trek: trekId,
                        user: req.user.id,
                        adminApproval: 'approved',
                        status: 'confirmed',
                    });

                    if (!hasApprovedBooking) {
                        return res.status(403).json({ message: 'You do not have access to this solo trek chat. Your booking must be approved first.' });
                    }
                }
            }

            // For group treks, verify access with approved booking
            if (trek.trekType === 'group') {
                const isGuide = trek.guide && trek.guide.toString() === req.user.id.toString();
                if (!isGuide) {
                    const hasApprovedBooking = await Booking.findOne({
                        trek: trekId,
                        user: req.user.id,
                        adminApproval: 'approved',
                        status: 'confirmed',
                    });

                    if (!hasApprovedBooking) {
                        return res.status(403).json({ message: 'You do not have access to this trek chat. Your booking must be approved first.' });
                    }
                }
            }

            messageData.trek = trekId;
        } else {
            return res.status(400).json({ message: 'Either groupId or trekId is required' });
        }

        const message = await Message.create(messageData);

        const populatedMessage = await Message.findById(message._id)
            .populate('sender', 'username role');

        res.status(201).json(populatedMessage);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};
