const mongoose = require('mongoose');

const bookingSchema = new mongoose.Schema({
    trek: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'Trek',
        required: true,
    },
    user: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
        required: true,
    },
    status: {
        type: String,
        enum: ['pending', 'confirmed', 'cancelled'],
        default: 'pending',
    },
    adminApproval: {
        type: String,
        enum: ['pending', 'approved', 'rejected'],
        default: 'pending',
    },
    paymentStatus: {
        type: String,
        enum: ['pending', 'paid'],
        default: 'pending',
    },
    createdAt: {
        type: Date,
        default: Date.now,
    },
});

module.exports = mongoose.model('Booking', bookingSchema);
