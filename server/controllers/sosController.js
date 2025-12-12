const SOS = require('../models/SOS');

// @desc    Send SOS Alert
// @route   POST /api/sos
// @access  Private
exports.sendSOS = async (req, res) => {
    const { lat, lng } = req.body;

    try {
        const sos = await SOS.create({
            user: req.user.id,
            location: { lat, lng },
        });

        res.status(201).json(sos);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};

// @desc    Get all active SOS alerts
// @route   GET /api/sos
// @access  Private (Admin/Guide)
exports.getSOSAlerts = async (req, res) => {
    try {
        const alerts = await SOS.find({ status: 'active' }).populate('user', 'username email');
        res.json(alerts);
    } catch (error) {
        res.status(500).json({ message: error.message });
    }
};
