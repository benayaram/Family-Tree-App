const express = require('express');
const router = express.Router();
const ChatMessage = require('../models/ChatMessage');
const User = require('../models/User');
const auth = require('../middleware/auth');
const Pusher = require('pusher');
const { upload, handleFileUpload } = require('./documents');

// Setup Pusher if credentials exist
let pusher = null;
const isPusherConfigured = 
  process.env.PUSHER_APP_ID && 
  process.env.PUSHER_KEY && 
  process.env.PUSHER_SECRET && 
  process.env.PUSHER_CLUSTER;

if (isPusherConfigured) {
  pusher = new Pusher({
    appId: process.env.PUSHER_APP_ID,
    key: process.env.PUSHER_KEY,
    secret: process.env.PUSHER_SECRET,
    cluster: process.env.PUSHER_CLUSTER,
    useTLS: true
  });
  console.log('Pusher Channels client initialized.');
} else {
  console.log('No Pusher credentials found. Relying on Server-Sent Events (SSE) for real-time updates.');
}

// Active SSE client connections
let sseClients = [];

// @route   GET api/chat/stream
// @desc    Server-Sent Events endpoint for real-time message notifications
// @access  Private
router.get('/stream', auth, (req, res) => {
  const familyId = req.user.familyId;
  const clientId = req.user.id + '-' + Date.now();

  // Set headers for SSE
  res.writeHead(200, {
    'Content-Type': 'text/event-stream',
    'Cache-Control': 'no-cache',
    'Connection': 'keep-alive',
    // CORS headers just in case
    'Access-Control-Allow-Origin': '*'
  });

  // Keep connection alive with simple heartbeat every 15 seconds
  const keepAliveInterval = setInterval(() => {
    res.write(': keep-alive\n\n');
  }, 15000);

  // Send initial connected event
  res.write(`data: ${JSON.stringify({ type: 'connected', msg: 'SSE Connected' })}\n\n`);

  // Add client to active pool
  const newClient = {
    id: clientId,
    familyId,
    res
  };
  sseClients.push(newClient);
  // console.log(`Client connected to chat stream: ${clientId} (${sseClients.length} total active clients)`);

  // Remove client on connection close
  req.on('close', () => {
    clearInterval(keepAliveInterval);
    sseClients = sseClients.filter(c => c.id !== clientId);
    // console.log(`Client disconnected from chat stream: ${clientId} (${sseClients.length} active clients)`);
  });
});

// Helper to broadcast message to all channels
function broadcastMessage(familyId, message) {
  // 1. Broadcast via Pusher if configured
  if (pusher) {
    pusher.trigger(`chat-${familyId}`, 'new-message', message).catch(err => {
      console.error('Pusher broadcast error:', err);
    });
  }

  // 2. Broadcast via SSE
  sseClients.forEach(client => {
    if (client.familyId === familyId) {
      // Secure direct messaging broadcast
      if (message.isDirect) {
        const clientIdUser = client.id.split('-')[0];
        const isSender = clientIdUser === message.senderId.toString();
        const isRecipient = clientIdUser === message.recipientId.toString();
        if (!isSender && !isRecipient) return;
      }
      try {
        client.res.write(`data: ${JSON.stringify(message)}\n\n`);
      } catch (err) {
        console.error('SSE send error for client:', client.id, err.message);
      }
    }
  });
}

// @route   GET api/chat
// @desc    Get chat messages for family
// @access  Private
router.get('/', auth, async (req, res) => {
  try {
    // Return last 100 messages (non-direct)
    const messages = await ChatMessage.find({ 
      familyId: req.user.familyId,
      isDirect: { $ne: true } 
    })
      .sort({ createdAt: -1 })
      .limit(100);
    // Return in chronological order
    res.json(messages.reverse());
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   POST api/chat
// @desc    Send a text message
// @access  Private
router.post('/', auth, async (req, res) => {
  const { content, isDirect, recipientId, type } = req.body;

  if (!content) {
    return res.status(400).json({ msg: 'Message content is empty' });
  }

  const msgType = type || 'text';

  try {
    let recipientName = '';
    if (isDirect && recipientId) {
      const recipientUser = await User.findById(recipientId);
      if (recipientUser) {
        recipientName = recipientUser.name;
      }
    }

    const newMessage = new ChatMessage({
      familyId: req.user.familyId,
      senderId: req.user.id,
      senderName: req.user.name,
      content,
      type: msgType,
      isDirect: !!isDirect,
      recipientId: isDirect ? recipientId : null,
      recipientName: isDirect ? recipientName : '',
    });

    const message = await newMessage.save();

    // Broadcast message
    broadcastMessage(req.user.familyId, message);

    // Push Notifications
    try {
      const isImg = msgType === 'image';
      const notificationTitle = isDirect 
        ? (isImg ? `New Photo from ${req.user.name}` : `New Message from ${req.user.name}`)
        : (isImg ? `${req.user.name} shared a Photo` : `${req.user.name} in Group Chat`);
      const notificationBody = isImg ? '📷 Sent a photo' : (content || 'Sent a message');

      if (isDirect && recipientId) {
        const recipientUser = await User.findById(recipientId);
        if (recipientUser && recipientUser.fcmToken) {
          global.sendPushNotification(recipientUser.fcmToken, {
            title: notificationTitle,
            body: notificationBody,
            data: {
              type: 'chat',
              isDirect: 'true',
              senderId: req.user.id,
              senderName: req.user.name,
            }
          });
        }
      } else {
        const otherUsers = await User.find({
          familyId: req.user.familyId,
          _id: { $ne: req.user.id }
        });
        const tokens = otherUsers.map(u => u.fcmToken).filter(t => !!t);
        if (tokens.length > 0) {
          global.sendPushNotification(tokens, {
            title: notificationTitle,
            body: notificationBody,
            data: {
              type: 'chat',
              isDirect: 'false',
              senderId: req.user.id,
              senderName: req.user.name,
            }
          });
        }
      }
    } catch (pushErr) {
      console.error('Push Notification sending error:', pushErr.message);
    }

    res.json(message);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   POST api/chat/voice
// @desc    Send a voice message (upload audio file first)
// @access  Private
router.post('/voice', auth, upload.single('file'), async (req, res) => {
  if (!req.file) {
    return res.status(400).json({ msg: 'No audio file uploaded' });
  }

  const duration = req.body.duration ? parseInt(req.body.duration) : 0;
  const isDirect = req.body.isDirect === 'true';
  const recipientId = req.body.recipientId;

  try {
    const voiceUrl = await handleFileUpload(req.file);
    let recipientName = '';
    if (isDirect && recipientId) {
      const recipientUser = await User.findById(recipientId);
      if (recipientUser) {
        recipientName = recipientUser.name;
      }
    }

    const newMessage = new ChatMessage({
      familyId: req.user.familyId,
      senderId: req.user.id,
      senderName: req.user.name,
      content: 'Voice Note',
      type: 'voice',
      voiceUrl,
      duration,
      isDirect,
      recipientId: isDirect ? recipientId : null,
      recipientName: isDirect ? recipientName : '',
    });

    const message = await newMessage.save();

    // Broadcast message
    broadcastMessage(req.user.familyId, message);

    // Push Notifications
    try {
      if (isDirect && recipientId) {
        const recipientUser = await User.findById(recipientId);
        if (recipientUser && recipientUser.fcmToken) {
          global.sendPushNotification(recipientUser.fcmToken, {
            title: `Voice Note from ${req.user.name}`,
            body: '🎤 Sent a voice message',
            data: {
              type: 'chat',
              isDirect: 'true',
              senderId: req.user.id,
              senderName: req.user.name,
            }
          });
        }
      } else {
        const otherUsers = await User.find({
          familyId: req.user.familyId,
          _id: { $ne: req.user.id }
        });
        const tokens = otherUsers.map(u => u.fcmToken).filter(t => !!t);
        if (tokens.length > 0) {
          global.sendPushNotification(tokens, {
            title: `Voice Note from ${req.user.name} in Group Chat`,
            body: '🎤 Sent a voice message',
            data: {
              type: 'chat',
              isDirect: 'false',
              senderId: req.user.id,
              senderName: req.user.name,
            }
          });
        }
      }
    } catch (pushErr) {
      console.error('Push Notification sending error:', pushErr.message);
    }

    res.json(message);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error during voice note upload');
  }
});

// @route   GET api/chat/users
// @desc    Get all other family users for direct messaging selection with last message summaries
// @access  Private
router.get('/users', auth, async (req, res) => {
  try {
    const users = await User.find({ 
      familyId: req.user.familyId,
      _id: { $ne: req.user.id } 
    }).select('name email').lean();

    const usersWithLastMsg = await Promise.all(users.map(async (u) => {
      const lastMsg = await ChatMessage.findOne({
        familyId: req.user.familyId,
        isDirect: true,
        $or: [
          { senderId: req.user.id, recipientId: u._id },
          { senderId: u._id, recipientId: req.user.id }
        ]
      })
      .sort({ createdAt: -1 })
      .lean();

      return {
        ...u,
        lastMessage: lastMsg ? lastMsg.content : 'No messages yet',
        lastMessageTime: lastMsg ? lastMsg.createdAt : null,
        lastMessageType: lastMsg ? lastMsg.type : 'text'
      };
    }));

    // Sort users by last message time (most recent first)
    usersWithLastMsg.sort((a, b) => {
      if (!a.lastMessageTime) return 1;
      if (!b.lastMessageTime) return -1;
      return new Date(b.lastMessageTime) - new Date(a.lastMessageTime);
    });

    res.json(usersWithLastMsg);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   GET api/chat/direct/:recipientId
// @desc    Get 1-to-1 direct chat history
// @access  Private
router.get('/direct/:recipientId', auth, async (req, res) => {
  try {
    const messages = await ChatMessage.find({
      familyId: req.user.familyId,
      isDirect: true,
      $or: [
        { senderId: req.user.id, recipientId: req.params.recipientId },
        { senderId: req.params.recipientId, recipientId: req.user.id }
      ]
    })
    .sort({ createdAt: -1 })
    .limit(100);
    res.json(messages.reverse());
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

module.exports = router;
