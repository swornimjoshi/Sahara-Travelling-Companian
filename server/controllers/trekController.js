const Trek = require('../models/Trek');

// @desc    Get all treks (filtered by guide if guide user is authenticated)
// @route   GET /api/treks
// @access  Public (with optional auth)
exports.getTreks = async (req, res) => {
    try {
        let query = {};

        // Admin sees all treks (including pending)
        if (req.user && req.user.role === 'admin') {
            // no additional filter
        } else if (req.user && req.user.role === 'guide') {
            // Guide sees their treks (including pending)
            query.guide = req.user.id;
        } else {
            // Travelers: only approved treks
            query.approvalStatus = 'approved';
        }

        const treks = await Trek.find(query)
            .populate('guide', 'username email')
            .populate('createdBy', 'username email')
            .sort({ createdAt: -1 });
        res.json(treks);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Get pending treks (admin)
// @route   GET /api/treks/pending/list
// @access  Private (Admin)
exports.getPendingTreks = async (req, res) => {
    try {
        if (!req.user || req.user.role !== 'admin') {
            return res.status(403).json({ message: 'Only admins can access this' });
        }

        // Get treks that are either pending approval OR have pending guide requests
        const treks = await Trek.find({
            $or: [
                { approvalStatus: 'pending' },
                { 
                    guideRequestStatus: 'pending',
                    requestedGuides: {
                        $elemMatch: { status: 'pending' }
                    }
                }
            ]
        })
        .populate('guide', 'username email')
        .populate('createdBy', 'username email')
        .populate('requestedGuides.guide', 'username email')
        .sort({ createdAt: -1 });

        res.json(treks);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Approve or reject a trek (admin)
// @route   PUT /api/treks/:id/approval
// @access  Private (Admin)
exports.updateTrekApproval = async (req, res) => {
    const { approval } = req.body; // 'approved' or 'rejected'

    try {
        if (!req.user || req.user.role !== 'admin') {
            return res.status(403).json({ message: 'Only admins can approve treks' });
        }

        if (!['approved', 'rejected'].includes(approval)) {
            return res.status(400).json({ message: 'Invalid approval status' });
        }

        const trek = await Trek.findById(req.params.id);
        if (!trek) {
            return res.status(404).json({ message: 'Trek not found' });
        }

        trek.approvalStatus = approval;
        trek.approvedBy = approval === 'approved' ? req.user.id : null;
        trek.approvedAt = approval === 'approved' ? new Date() : null;
        await trek.save();

        const populated = await Trek.findById(trek._id)
            .populate('guide', 'username email')
            .populate('createdBy', 'username email');

        res.json(populated);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Create a new trek
// @route   POST /api/treks
// @access  Private (Guide/Admin)
exports.createTrek = async (req, res) => {
    const { title, description, date, cost, maxMembers, locationStart, locationEnd, guideId, trekType, thumbnail } = req.body;

    try {
        // Basic validation
        if (!title || !description || !locationStart || !locationEnd) {
            return res.status(400).json({ message: 'Title, description, and locations are required' });
        }

        // Validate cost
        if (!cost || isNaN(cost) || cost <= 0) {
            return res.status(400).json({ message: 'Cost must be a positive number' });
        }

        // Validate maxMembers
        if (!maxMembers || isNaN(maxMembers) || maxMembers < 1) {
            return res.status(400).json({ message: 'Max members must be at least 1' });
        }

        // Validate trekType
        const finalTrekType = trekType || 'group';
        if (!['solo', 'group'].includes(finalTrekType)) {
            return res.status(400).json({ message: 'Trek type must be either "solo" or "group"' });
        }

        // Validate maxMembers based on trekType
        if (finalTrekType === 'solo' && maxMembers !== 1) {
            return res.status(400).json({ message: 'Solo treks must have exactly 1 member (guide + 1 user)' });
        }

        if (finalTrekType === 'group' && maxMembers < 2) {
            return res.status(400).json({ message: 'Group treks must have at least 2 members (guide + at least 1 member)' });
        }

        // Validate thumbnail size if provided (max 5MB when decoded)
        if (thumbnail) {
            const base64Data = thumbnail.split(',')[1] || thumbnail;
            const sizeInBytes = (base64Data.length * 3) / 4;
            const sizeInMB = sizeInBytes / (1024 * 1024);

            if (sizeInMB > 5) {
                return res.status(400).json({ message: 'Image size must be less than 5MB' });
            }
        }

        // If admin is creating a trek
        if (req.user.role === 'admin') {
            // For group treks, guide is required
            if (finalTrekType === 'group' && !guideId) {
                return res.status(400).json({ message: 'Guide assignment is required for group treks' });
            }

            // If guideId is provided, validate it
            if (guideId) {
                const assignedGuide = await require('../models/User').findById(guideId);
                if (!assignedGuide || assignedGuide.role !== 'guide') {
                    return res.status(400).json({ message: 'Invalid guide ID' });
                }
            }

            const trek = await Trek.create({
                title,
                description,
                guide: guideId || null, // Can be null for solo treks created by admin
                createdBy: req.user.id,
                date,
                cost: Number(cost),
                maxMembers: Number(maxMembers),
                locationStart,
                locationEnd,
                trekType: finalTrekType,
                thumbnail: thumbnail || null,
                approvalStatus: 'approved',
                approvedBy: req.user.id,
                approvedAt: new Date(),
            });

            const populatedTrek = await Trek.findById(trek._id)
                .populate('guide', 'username email')
                .populate('createdBy', 'username email');

            return res.status(201).json(populatedTrek);
        }

        // If guide is creating their own trek
        // Validate maxMembers for guide-created treks
        if (finalTrekType === 'solo' && maxMembers !== 1) {
            return res.status(400).json({ message: 'Solo treks must have exactly 1 member' });
        }

        if (finalTrekType === 'group' && maxMembers < 2) {
            return res.status(400).json({ message: 'Group treks must have at least 2 members' });
        }

        const trek = await Trek.create({
            title,
            description,
            guide: req.user.id, // Auto-assign the guide who created the trek
            createdBy: req.user.id,
            date,
            cost: Number(cost),
            maxMembers: Number(maxMembers),
            locationStart,
            locationEnd,
            trekType: finalTrekType,
            thumbnail: thumbnail || null,
            approvalStatus: 'pending',
        });

        const populatedTrek = await Trek.findById(trek._id)
            .populate('guide', 'username email')
            .populate('createdBy', 'username email');

        res.status(201).json(populatedTrek);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Get trek by ID
// @route   GET /api/treks/:id
// @access  Public
exports.getTrekById = async (req, res) => {
    try {
        const trek = await Trek.findById(req.params.id).populate('guide', 'username email');
        if (trek) {
            res.json(trek);
        } else {
            res.status(404).json({ message: 'Trek not found' });
        }
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Update trek status
// @route   PUT /api/treks/:id/status
// @access  Private (Guide/Admin)
exports.updateTrekStatus = async (req, res) => {
    const { status } = req.body;

    try {
        const trek = await Trek.findById(req.params.id);

        if (!trek) {
            return res.status(404).json({ message: 'Trek not found' });
        }

        trek.status = status;
        await trek.save();

        res.json(trek);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Get bookings for a trek (with payment status)
// @route   GET /api/treks/:id/bookings
// @access  Private (Guide/Admin)
exports.getTrekBookings = async (req, res) => {
    try {
        const Booking = require('../models/Booking');
        const bookings = await Booking.find({ trek: req.params.id })
            .populate('user', 'username email');
        res.json(bookings);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};
