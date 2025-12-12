const Trek = require('../models/Trek');
const Group = require('../models/Group');
const User = require('../models/User');

// @desc    Request a guide for a trek
// @route   POST /api/treks/:id/request-guide
// @access  Private (Admin)
exports.requestGuide = async (req, res) => {
    try {
        const { guideId } = req.body;
        const trek = await Trek.findById(req.params.id);

        if (!trek) {
            return res.status(404).json({ message: 'Trek not found' });
        }

        // Check if guide exists and is actually a guide
        const guide = await User.findById(guideId);
        if (!guide || guide.role !== 'guide') {
            return res.status(400).json({ message: 'Invalid guide ID' });
        }

        // Check if guide is already assigned to another trek on the same day
        const existingTrek = await Trek.findOne({
            'guide': guideId,
            'date': {
                $gte: new Date(trek.date).setHours(0, 0, 0, 0),
                $lt: new Date(trek.date).setHours(23, 59, 59, 999)
            },
            '_id': { $ne: trek._id },
            'guideRequestStatus': 'accepted'
        });

        if (existingTrek) {
            return res.status(400).json({ 
                message: 'Guide is already assigned to another trek on this date' 
            });
        }

        // Add guide to requested guides or update if already exists
        const existingRequestIndex = trek.requestedGuides.findIndex(
            r => r.guide.toString() === guideId
        );

        if (existingRequestIndex >= 0) {
            trek.requestedGuides[existingRequestIndex].status = 'pending';
            trek.requestedGuides[existingRequestIndex].requestedAt = new Date();
        } else {
            trek.requestedGuides.push({
                guide: guideId,
                status: 'pending'
            });
        }

        trek.guideRequestStatus = 'pending';
        await trek.save();

        res.status(200).json({
            message: 'Guide request sent successfully',
            trek
        });
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Respond to guide request
// @route   PUT /api/treks/:id/respond-request
// @access  Private (Guide)
exports.respondToRequest = async (req, res) => {
    try {
        const { status } = req.body; // 'accepted' or 'rejected'
        const trek = await Trek.findById(req.params.id);

        if (!trek) {
            return res.status(404).json({ message: 'Trek not found' });
        }

        // Find the guide's request
        const guideRequest = trek.requestedGuides.find(
            r => r.guide.toString() === req.user.id
        );

        if (!guideRequest) {
            return res.status(404).json({ message: 'No pending request found' });
        }

        if (status === 'accepted') {
            // Check if guide is already assigned to another trek on the same day
            const existingTrek = await Trek.findOne({
                'guide': req.user.id,
                'date': {
                    $gte: new Date(trek.date).setHours(0, 0, 0, 0),
                    $lt: new Date(trek.date).setHours(23, 59, 59, 999)
                },
                '_id': { $ne: trek._id },
                'guideRequestStatus': 'accepted'
            });

            if (existingTrek) {
                return res.status(400).json({ 
                    message: 'You are already assigned to another trek on this date' 
                });
            }

            // Update all requests for this guide
            trek.requestedGuides.forEach(request => {
                if (request.guide.toString() === req.user.id) {
                    request.status = status;
                } else {
                    // Reject other pending requests
                    if (request.status === 'pending') {
                        request.status = 'rejected';
                    }
                }
            });

            trek.guide = req.user.id;
            trek.guideRequestStatus = 'accepted';

            // Create or update group for this trek
            let group = await Group.findOne({ trek: trek._id });
            if (!group) {
                group = new Group({
                    name: `${trek.title} Group`,
                    trek: trek._id,
                    guide: req.user.id,
                    maxMembers: trek.maxMembers,
                    status: 'open'
                });
            } else {
                group.guide = req.user.id;
            }
            await group.save();

        } else {
            guideRequest.status = 'rejected';
            
            // If this was the last pending request, update trek status
            const hasPendingRequests = trek.requestedGuides.some(
                r => r.status === 'pending' && r.guide.toString() !== req.user.id
            );
            
            if (!hasPendingRequests) {
                trek.guideRequestStatus = 'rejected';
            }
        }

        await trek.save();
        
        res.status(200).json({
            message: `Request ${status} successfully`,
            trek
        });

    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Get guide requests for current guide
// @route   GET /api/treks/guide/requests
// @access  Private (Guide)
exports.getGuideRequests = async (req, res) => {
    try {
        const requests = await Trek.find({
            requestedGuides: {
                $elemMatch: {
                    guide: req.user.id,
                    status: 'pending'
                }
            }
        })
        .populate('createdBy', 'username email')
        .sort({ date: 1 });

        res.status(200).json(requests);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};
