# Admin Account Creation Script

This script allows you to create an admin account for the Sahara Treks application.

## Usage

### Method 1: Command Line Arguments

```bash
node scripts/createAdmin.js <username> <email> <password>
```

Example:
```bash
node scripts/createAdmin.js admin admin@sahara.com Admin123!
```

### Method 2: Using npm script

```bash
npm run create-admin -- <username> <email> <password>
```

Example:
```bash
npm run create-admin -- admin admin@sahara.com Admin123!
```

### Method 3: Environment Variables

Set the following environment variables and run the script:

```bash
ADMIN_USERNAME=admin ADMIN_EMAIL=admin@sahara.com ADMIN_PASSWORD=Admin123! node scripts/createAdmin.js
```

Or create a `.env` file in the server directory:
```
ADMIN_USERNAME=admin
ADMIN_EMAIL=admin@sahara.com
ADMIN_PASSWORD=Admin123!
```

Then run:
```bash
node scripts/createAdmin.js
```

### Method 4: Interactive Mode

If no arguments or environment variables are provided, the script will prompt you for input:

```bash
node scripts/createAdmin.js
```

## Requirements

- MongoDB must be running and accessible
- Database connection string must be set in `.env` file or use default `mongodb://127.0.0.1:27017/sahara`
- The email must be unique (not already registered)
- The username must be unique (not already registered)
- Password must be at least 6 characters long

## Example Output

```
✓ MongoDB Connected: 127.0.0.1

✓ Admin account created successfully!
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  Username: admin
  Email:    admin@sahara.com
  Role:     admin
  ID:       507f1f77bcf86cd799439011
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

✓ Database connection closed
```

## Error Handling

The script will exit with an error if:
- Database connection fails
- User with the same email or username already exists
- Invalid email format
- Password is too short (less than 6 characters)
- Required fields are missing




