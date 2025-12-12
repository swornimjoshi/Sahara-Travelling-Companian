const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');
require('dotenv').config();

// Import User model
const User = require('../models/User');

// Database connection
const connectDB = async () => {
    try {
        const conn = await mongoose.connect(
            process.env.MONGO_URI || 'mongodb://127.0.0.1:27017/sahara'
        );
        console.log(`✓ MongoDB Connected: ${conn.connection.host}`);
        return true;
    } catch (error) {
        console.error(`✗ Error connecting to MongoDB: ${error.message}`);
        process.exit(1);
    }
};

// Create admin user
const createAdmin = async (username, email, password) => {
    try {
        // Check if user already exists
        const existingUser = await User.findOne({
            $or: [{ email }, { username }]
        });

        if (existingUser) {
            console.error(`✗ User already exists with email: ${email} or username: ${username}`);
            process.exit(1);
        }

        // Hash password
        const salt = await bcrypt.genSalt(10);
        const hashedPassword = await bcrypt.hash(password, salt);

        // Create admin user
        const admin = await User.create({
            username,
            email,
            password: hashedPassword,
            role: 'admin',
        });

        console.log('\n✓ Admin account created successfully!');
        console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
        console.log(`  Username: ${admin.username}`);
        console.log(`  Email:    ${admin.email}`);
        console.log(`  Role:     ${admin.role}`);
        console.log(`  ID:       ${admin._id}`);
        console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n');

        return admin;
    } catch (error) {
        console.error(`✗ Error creating admin: ${error.message}`);
        process.exit(1);
    }
};

// Main function
const main = async () => {
    // Get arguments from command line or environment variables
    const args = process.argv.slice(2);
    
    let username, email, password;

    // Check if arguments are provided
    if (args.length >= 3) {
        username = args[0];
        email = args[1];
        password = args[2];
    } else if (process.env.ADMIN_USERNAME && process.env.ADMIN_EMAIL && process.env.ADMIN_PASSWORD) {
        // Use environment variables
        username = process.env.ADMIN_USERNAME;
        email = process.env.ADMIN_EMAIL;
        password = process.env.ADMIN_PASSWORD;
    } else {
        // Prompt for input (requires readline)
        const readline = require('readline');
        const rl = readline.createInterface({
            input: process.stdin,
            output: process.stdout
        });

        const question = (query) => new Promise((resolve) => rl.question(query, resolve));

        console.log('\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
        console.log('  Create Admin Account');
        console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n');

        username = await question('Enter username: ');
        email = await question('Enter email: ');
        password = await question('Enter password: ');

        rl.close();
    }

    // Validate inputs
    if (!username || !email || !password) {
        console.error('✗ Error: Username, email, and password are required');
        console.log('\nUsage:');
        console.log('  node createAdmin.js <username> <email> <password>');
        console.log('\nOr set environment variables:');
        console.log('  ADMIN_USERNAME=admin ADMIN_EMAIL=admin@example.com ADMIN_PASSWORD=password123 node createAdmin.js');
        process.exit(1);
    }

    // Validate email format
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(email)) {
        console.error('✗ Error: Invalid email format');
        process.exit(1);
    }

    // Validate password length
    if (password.length < 6) {
        console.error('✗ Error: Password must be at least 6 characters long');
        process.exit(1);
    }

    // Connect to database
    await connectDB();

    // Create admin
    await createAdmin(username, email, password);

    // Close connection
    await mongoose.connection.close();
    console.log('✓ Database connection closed\n');
    process.exit(0);
};

// Run the script
main().catch((error) => {
    console.error('✗ Unexpected error:', error);
    process.exit(1);
});




