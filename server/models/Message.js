const mongoose = require('mongoose');

const messageSchema = new mongoose.Schema({
    trek: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'Trek',
        required: false, // Optional if group is provided
    },
    group: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'Group',
        required: false, // Optional if trek is provided (for backward compatibility)
    },
    sender: {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'User',
        required: true,
    },
    content: {
        type: String,
        required: true,
    },
    messageType: {
        type: String,
        enum: ['text', 'payment'],
        default: 'text',
    },
    createdAt: {
        type: Date,
        default: Date.now,
    },
});

module.exports = mongoose.model('Message', messageSchema);
