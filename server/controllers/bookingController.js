const Booking = require('../models/Booking');
const Trek = require('../models/Trek');

// @desc    Book a trek (request for solo, request for group)
// @route   POST /api/bookings
// @access  Private (User)
exports.createBooking = async (req, res) => {
    const { trekId } = req.body;

    try {
        const trek = await Trek.findById(trekId);
        if (!trek) {
            return res.status(404).json({ message: 'Trek not found' });
        }

        // Only allow booking approved treks
        if (trek.approvalStatus !== 'approved') {
            return res.status(400).json({ message: 'This trek is not approved yet' });
        }

        // Check if user already has a booking for this trek
        const existingBooking = await Booking.findOne({
            trek: trekId,
            user: req.user.id,
        });

        if (existingBooking) {
            return res.status(400).json({ message: 'You already have a booking for this trek' });
        }

        // All bookings require guide approval
        const booking = await Booking.create({
            trek: trekId,
            user: req.user.id,
            status: 'pending',
            adminApproval: 'pending',
        });

        const populatedBooking = await Booking.findById(booking._id)
            .populate('trek', 'title trekType approvalStatus guide')
            .populate('user', 'username email');

        res.status(201).json(populatedBooking);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Get my bookings
// @route   GET /api/bookings/my
// @access  Private
exports.getMyBookings = async (req, res) => {
    try {
        const bookings = await Booking.find({ user: req.user.id })
            .populate('trek', 'title description trekType locationStart locationEnd cost status')
            .populate('user', 'username email')
            .sort({ createdAt: -1 });
        res.json(bookings);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Get pending bookings (for admin/guide approval)
// @route   GET /api/bookings/pending
// @access  Private (Admin/Guide)
exports.getPendingBookings = async (req, res) => {
    try {
        if (!req.user) {
            return res.status(403).json({ message: 'Not authorized' });
        }

        // Guides: see pending bookings for treks they guide or are requested for
        if (req.user.role === 'guide') {
            // First find all treks assigned to this guide OR where guide is requested
            const Trek = require('../models/Trek');
            
            console.log(`[Guide Bookings] Finding treks for guide: ${req.user.id}`);

            const guideTreks = await Trek.find({
                $or: [
                    { guide: req.user.id }, // Already assigned
                    { 
                        requestedGuides: {
                            $elemMatch: {
                                guide: req.user.id,
                                status: 'pending'
                            }
                        }
                    } // Pending guide request
                ]
            }).select('_id');
            
            console.log(`[Guide Bookings] Found ${guideTreks.length} treks for this guide`);
            
            const trekIds = guideTreks.map(t => t._id);

            // If no treks found, return empty array
            if (trekIds.length === 0) {
                console.log(`[Guide Bookings] No treks found, returning empty array`);
                return res.json([]);
            }

            // Then find bookings for those treks
            const bookings = await Booking.find({
                adminApproval: 'pending',
                status: 'pending',
                trek: { $in: trekIds }
            })
                .populate({
                    path: 'trek',
                    select: 'title trekType locationStart locationEnd cost guide thumbnail',
                })
                .populate('user', 'username email')
                .sort({ createdAt: -1 });

            console.log(`[Guide Bookings] Found ${bookings.length} pending bookings for this guide`);
            return res.json(bookings);
        }

        // Admins: allow visibility of all pending bookings (read-only)
        if (req.user.role === 'admin') {
            const bookings = await Booking.find({
                adminApproval: 'pending',
                status: 'pending',
            })
                .populate('trek', 'title trekType locationStart locationEnd cost guide')
                .populate('user', 'username email')
                .sort({ createdAt: -1 });

            return res.json(bookings);
        }

        return res.status(403).json({ message: 'Only guides or admins can access this' });
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Approve or reject a booking (solo or group)
// @route   PUT /api/bookings/:id/approval
// @access  Private (Admin/Guide)
exports.updateBookingApproval = async (req, res) => {
    const { approval } = req.body; // 'approved' or 'rejected'
    const Group = require('../models/Group');

    try {
        if (!req.user) {
            return res.status(403).json({ message: 'Not authorized' });
        }

        if (!['approved', 'rejected'].includes(approval)) {
            return res.status(400).json({ message: 'Invalid approval status' });
        }

        const booking = await Booking.findById(req.params.id).populate('trek');
        if (!booking) {
            return res.status(404).json({ message: 'Booking not found' });
        }

        // Only the assigned guide or admin can approve
        const isGuide = booking.trek.guide && booking.trek.guide.toString() === req.user.id.toString();
        const isAdmin = req.user.role === 'admin';
        if (!isGuide && !isAdmin) {
            return res.status(403).json({ message: 'Only the assigned guide or admin can approve this booking' });
        }

        booking.adminApproval = approval;
        booking.status = approval === 'approved' ? 'confirmed' : 'cancelled';
        await booking.save();

        // If approved, automatically add user to a group
        if (approval === 'approved') {
            const trek = booking.trek;
            
            // Check if trek has a guide assigned
            if (!trek.guide) {
                return res.status(400).json({ 
                    message: 'Cannot approve booking: Trek has no guide assigned. Please assign a guide first.' 
                });
            }

        // Find existing open groups for this trek
        let group = await Group.findOne({
            trek: trek._id,
            status: { $in: ['open', 'full'] }
        }).sort({ createdAt: 1 }); // Get the oldest open group

            // If no open group exists, create a new one
            if (!group) {
                // Get all groups for this trek to count total members
                const allGroups = await Group.find({ trek: trek._id });
                const totalMembers = allGroups.reduce((sum, g) => sum + g.members.length, 0);
                
                // Check if trek has reached maximum capacity across all groups
                if (totalMembers >= trek.maxMembers) {
                    return res.status(400).json({ 
                        message: 'Cannot approve booking: Trek has reached maximum capacity' 
                    });
                }

                // Create a new group with the approved user as first member
                const groupNumber = allGroups.length + 1;
                group = await Group.create({
                    name: `${trek.title} - Group ${groupNumber}`,
                    trek: trek._id,
                    guide: trek.guide,
                    maxMembers: trek.maxMembers,
                    members: [booking.user], // First member is the approved user
                    status: 'open',
                });
            } else {
                // Add user to existing group if not full
                if (group.members.length >= group.maxMembers) {
                    // This group is full, check if we can create a new one
                    const allGroups = await Group.find({ trek: trek._id });
                    const totalMembers = allGroups.reduce((sum, g) => sum + g.members.length, 0);
                    
                    if (totalMembers >= trek.maxMembers) {
                        return res.status(400).json({ 
                            message: 'Cannot approve booking: Trek has reached maximum capacity' 
                        });
                    }
                    
                    // Create a new group
                    const groupNumber = allGroups.length + 1;
                    group = await Group.create({
                        name: `${trek.title} - Group ${groupNumber}`,
                        trek: trek._id,
                        guide: trek.guide,
                        maxMembers: trek.maxMembers,
                        members: [booking.user],
                        status: 'open',
                    });
                } else {
                    // Add user to existing group
                    const userIdString = booking.user.toString();
                    const isAlreadyMember = group.members.some(
                        memberId => memberId.toString() === userIdString
                    );
                    
                    if (!isAlreadyMember) {
                        group.members.push(booking.user);
                        
                        // Update status if full
                        if (group.members.length >= group.maxMembers) {
                            group.status = 'full';
                        }
                        
                        await group.save();
                    }
                }
            }

            // Populate the group for response
            const populatedGroup = await Group.findById(group._id)
                .populate('trek', 'title')
                .populate('guide', 'username email')
                .populate('members', 'username email');
        }

        const populatedBooking = await Booking.findById(booking._id)
            .populate('trek', 'title trekType')
            .populate('user', 'username email');

        res.json(populatedBooking);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};
