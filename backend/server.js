require('dotenv').config();
const express = require('express');
const cors = require('cors');
const path = require('path');
const connectDB = require('./config/db');

const app = express();

// Connect to Database
connectDB();

// Initialize Firebase Admin SDK
const admin = require('firebase-admin');
const fs = require('fs');

let firebaseApp = null;
const serviceAccountPath = path.join(__dirname, 'firebase-service-account.json');

if (fs.existsSync(serviceAccountPath)) {
  try {
    const serviceAccount = require(serviceAccountPath);
    firebaseApp = admin.initializeApp({
      credential: admin.credential.cert(serviceAccount)
    });
    console.log('Firebase Admin SDK initialized successfully.');
  } catch (error) {
    console.error('Firebase Admin initialization error:', error.message);
  }
} else {
  console.log('No firebase-service-account.json found. Push notifications will print to server logs (dry-run).');
}

global.sendPushNotification = async (tokens, notificationPayload) => {
  const targetTokens = Array.isArray(tokens) ? tokens.filter(t => !!t) : [tokens].filter(t => !!t);
  if (targetTokens.length === 0) return;

  if (firebaseApp) {
    try {
      const response = await admin.messaging().sendEachForMulticast({
        tokens: targetTokens,
        notification: {
          title: notificationPayload.title,
          body: notificationPayload.body,
        },
        data: notificationPayload.data || {},
      });
      console.log(`Successfully sent push notifications. Success: ${response.successCount}, Failure: ${response.failureCount}`);
    } catch (error) {
      console.error('Error sending push notification:', error.message);
    }
  } else {
    console.log(`[Push Notification Dry-Run] To: ${targetTokens.join(', ')} | Title: ${notificationPayload.title} | Body: ${notificationPayload.body}`);
  }
};

// Init Middleware
app.use(express.json());
app.use(cors());

// Serve static uploads folder (fallback local storage)
app.use('/uploads', express.static(path.join(__dirname, 'uploads')));

// Define Routes
app.use('/api/auth', require('./routes/auth'));
app.use('/api/profiles', require('./routes/profiles'));
app.use('/api/relationships', require('./routes/relationships'));
app.use('/api/notes', require('./routes/notes'));
app.use('/api/documents', require('./routes/documents'));
app.use('/api/chat', require('./routes/chat'));
app.use('/api/edits', require('./routes/edits'));

// Base Route
app.get('/', (req, res) => {
  res.send('Family Tree & Memory Hub API Running');
});

// Error handling middleware
app.use((err, req, res, next) => {
  console.error(err.stack);
  res.status(500).send({ error: 'Server Error occurred' });
});

const PORT = process.env.PORT || 5000;

app.listen(PORT, '0.0.0.0', () => {
  console.log(`Server started on port ${PORT}`);
});
