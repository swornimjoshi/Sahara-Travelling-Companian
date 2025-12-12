const express = require('express');
const cors = require('cors');
const http = require('http');
const { Server } = require('socket.io');

const connectDB = require('./config/db');
const authRoutes = require('./routes/auth');
const trekRoutes = require('./routes/treks');
const bookingRoutes = require('./routes/bookings');
const sosRoutes = require('./routes/sos');
const messageRoutes = require('./routes/messages');
const paymentRoutes = require('./routes/payments');
const groupRoutes = require('./routes/groups');

const app = express();
const server = http.createServer(app);
const io = new Server(server, {
    cors: {
        origin: "*",
        methods: ["GET", "POST"]
    }
});

const PORT = process.env.PORT || 3000;

// Connect to Database
connectDB();

// Middleware
app.use(cors());
// Increase JSON payload limit to 10MB (adjust as needed)
app.use(express.json({ limit: '50mb' }));
// If you also have URL-encoded data, increase its limit too
app.use(express.urlencoded({ extended: true, limit: '50mb' }));

// Make io available to other modules via app (before routes)
app.set('io', io);

// Routes
app.use('/api/auth', authRoutes);
app.use('/api/treks', trekRoutes);
app.use('/api/bookings', bookingRoutes);
app.use('/api/sos', sosRoutes);
app.use('/api/messages', messageRoutes);
app.use('/api/payments', paymentRoutes);
app.use('/api/groups', groupRoutes);

app.get('/', (req, res) => {
    res.send('Sahara Server is running!');
});

app.get('/api/health', (req, res) => {
    res.json({ status: 'ok', timestamp: new Date() });
});

// Socket.io for real-time features
io.on('connection', (socket) => {
    console.log('User connected:', socket.id);

    // Join group chat room
    socket.on('join_group', (groupId) => {
        socket.join(`group_${groupId}`);
        console.log(`User ${socket.id} joined group ${groupId}`);
    });

    // Leave group chat room
    socket.on('leave_group', (groupId) => {
        socket.leave(`group_${groupId}`);
        console.log(`User ${socket.id} left group ${groupId}`);
    });

    // Send message to group room
    socket.on('send_group_message', (data) => {
        io.to(`group_${data.groupId}`).emit('new_group_message', data.message);
        console.log(`Message sent to group ${data.groupId}`);
    });

    // Join solo trek chat room (guide + user only)
    socket.on('join_solo_trek', (trekId) => {
        socket.join(`solo_trek_${trekId}`);
        console.log(`User ${socket.id} joined solo trek ${trekId}`);
    });

    // Send message to solo trek room
    socket.on('send_solo_message', (data) => {
        io.to(`solo_trek_${data.trekId}`).emit('new_solo_message', data.message);
    });

    // Join trek chat room (backward compatibility)
    socket.on('join_trek', (trekId) => {
        socket.join(`trek_${trekId}`);
        console.log(`User ${socket.id} joined trek ${trekId}`);
    });

    // Send message to trek room (backward compatibility)
    socket.on('send_message', (data) => {
        io.to(`trek_${data.trekId}`).emit('new_message', data.message);
    });

    // Payment notification
    socket.on('payment_made', (data) => {
        if (data.groupId) {
            io.to(`group_${data.groupId}`).emit('payment_notification', data);
        } else if (data.trekId) {
            io.to(`trek_${data.trekId}`).emit('payment_notification', data);
        }
    });

    socket.on('disconnect', () => {
        console.log('User disconnected:', socket.id);
    });
});

// Start server
server.listen(PORT, () => {
    console.log(`Server is running on http://localhost:${PORT}`);
});