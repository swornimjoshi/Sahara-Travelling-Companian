const Booking = require('../models/Booking');
const Group = require('../models/Group');
const Message = require('../models/Message');
const Trek = require('../models/Trek');

// @desc    Process mock payment
// @route   POST /api/payments/process
// @access  Private
exports.processPayment = async (req, res) => {
    const { bookingId } = req.body;

    try {
        const booking = await Booking.findById(bookingId).populate('trek', 'title cost trekType');

        if (!booking) {
            return res.status(404).json({ message: 'Booking not found' });
        }

        // Mock payment processing - simulate delay
        await new Promise(resolve => setTimeout(resolve, 2000));

        // Update booking payment status
        booking.paymentStatus = 'paid';
        booking.status = 'confirmed';
        await booking.save();

        // Find the group this booking belongs to
        const group = await Group.findOne({
            trek: booking.trek._id,
            $or: [
                { members: booking.user },
                { guide: booking.user }
            ]
        }).populate('trek', 'title cost');

        let paymentMessage = null;
        let allPaymentsComplete = false;

        // If this is a group trek, create a payment message in the group chat
        if (group && booking.trek.trekType === 'group') {
            const User = require('../models/User');
            const user = await User.findById(booking.user);

            // Create payment message in group chat
            paymentMessage = await Message.create({
                group: group._id,
                trek: booking.trek._id,
                sender: booking.user,
                content: `${user?.username || 'User'} has completed payment of $${booking.trek.cost}`,
                messageType: 'payment',
            });

            const populatedMessage = await Message.findById(paymentMessage._id)
                .populate('sender', 'username role');

            // Emit payment message to group chat via socket
            const io = req.app.get('io');
            if (io) {
                io.to(`group_${group._id}`).emit('new_group_message', populatedMessage);
            }

            // Check if all group members (excluding guide) have paid
            // Find all bookings for group members (excluding the guide)
            const memberIds = group.members.filter(
                memberId => memberId.toString() !== group.guide.toString()
            );

            const allGroupBookings = await Booking.find({
                trek: booking.trek._id,
                user: { $in: memberIds },
                adminApproval: 'approved',
                status: 'confirmed'
            });

            // Check if all members who have bookings have paid
            // All bookings must exist for all members and all must be paid
            // Note: In practice, all group members should have bookings (added when approved)
            allPaymentsComplete = memberIds.length > 0 && 
                allGroupBookings.length === memberIds.length &&
                allGroupBookings.every(b => b.paymentStatus === 'paid');

            // If all members have paid, mark trek as completed
            if (allPaymentsComplete) {
                const trek = await Trek.findById(booking.trek._id);
                if (trek && trek.status !== 'completed') {
                    trek.status = 'completed';
                    await trek.save();

                    // Create a completion message
                    const completionMessage = await Message.create({
                        group: group._id,
                        trek: booking.trek._id,
                        sender: req.user.id,
                        content: `🎉 All payments completed! Trek "${trek.title}" is now ready to begin!`,
                        messageType: 'payment',
                    });

                    const populatedCompletionMessage = await Message.findById(completionMessage._id)
                        .populate('sender', 'username role');

                    // Emit completion message to group chat via socket
                    const io = req.app.get('io');
                    if (io) {
                        io.to(`group_${group._id}`).emit('new_group_message', populatedCompletionMessage);
                    }

                    // Return both messages
                    res.json({
                        success: true,
                        message: 'Payment processed successfully',
                        booking,
                        paymentMessage: populatedMessage,
                        completionMessage: populatedCompletionMessage,
                        allPaymentsComplete: true,
                        trekCompleted: true
                    });
                    return;
                }
            }

            res.json({
                success: true,
                message: 'Payment processed successfully',
                booking,
                paymentMessage: populatedMessage,
                allPaymentsComplete,
                remainingPayments: allGroupBookings.filter(b => b.paymentStatus !== 'paid').length
            });
        } else {
            // For solo treks, just process payment
            res.json({
                success: true,
                message: 'Payment processed successfully',
                booking
            });
        }
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};
