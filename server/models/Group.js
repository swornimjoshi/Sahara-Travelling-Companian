const mongoose = require('mongoose');

const groupSchema = new mongoose.Schema({
    name: {
        type: String,
        required: true,
    },
    trek: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'Trek',
        required: true,
    },
    guide: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
        required: true,
    },
    members: [{
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
    }],
    maxMembers: {
        type: Number,
        required: true,
    },
    status: {
        type: String,
        enum: ['open', 'full', 'closed'],
        default: 'open',
    },
    createdAt: {
        type: Date,
        default: Date.now,
    },
});

module.exports = mongoose.model('Group', groupSchema);




