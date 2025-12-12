const mongoose = require('mongoose');

const trekSchema = new mongoose.Schema({
    title: {
        type: String,
        required: true,
    },
    description: {
        type: String,
        required: true,
    },
    guide: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
        required: false, // Made optional for admin-created treks
    },
    guideRequestStatus: {
        type: String,
        enum: ['pending', 'accepted', 'rejected'],
        default: 'pending',
    },
    requestedGuides: [{
        guide: {
            type: mongoose.Schema.Types.ObjectId,
            ref: 'User'
        },
        status: {
            type: String,
            enum: ['pending', 'accepted', 'rejected'],
            default: 'pending'
        },
        requestedAt: {
            type: Date,
            default: Date.now
        }
    }],
    createdBy: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
        required: true, // Track who created the trek (admin or guide)
    },
    date: {
        type: Date,
        required: true,
    },
    cost: {
        type: Number,
        required: true,
    },
    maxMembers: {
        type: Number,
        required: true,
    },
    status: {
        type: String,
        enum: ['upcoming', 'ongoing', 'completed'],
        default: 'upcoming',
    },
    approvalStatus: {
        type: String,
        enum: ['pending', 'approved', 'rejected'],
        default: 'approved',
    },
    approvedBy: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
        required: false,
    },
    approvedAt: {
        type: Date,
        required: false,
    },
    trekType: {
        type: String,
        enum: ['solo', 'group'],
        default: 'group',
    },
    locationStart: {
        type: String,
        required: true,
    },
    locationEnd: {
        type: String,
        required: true,
    },
    startCoords: {
        lat: { type: Number, default: 27.7172 }, // Default to Kathmandu
        lng: { type: Number, default: 85.3240 },
    },
    endCoords: {
        lat: { type: Number, default: 27.7172 },
        lng: { type: Number, default: 85.3240 },
    },
    thumbnail: {
        type: String, // Base64 encoded image data
        required: false,
    },
    createdAt: {
        type: Date,
        default: Date.now,
    },
});

module.exports = mongoose.model('Trek', trekSchema);
