const mongoose = require('mongoose');

const ChatMessageSchema = new mongoose.Schema({
  familyId: {
    type: String,
    required: true,
    index: true,
  },
  senderId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true,
  },
  senderName: {
    type: String,
    required: true,
  },
  content: {
    type: String,
    default: '',
  },
  type: {
    type: String,
    enum: ['text', 'voice', 'image'],
    default: 'text',
  },
  voiceUrl: {
    type: String,
    default: '',
  },
  duration: {
    type: Number, // duration in seconds
    default: 0,
  },
  recipientId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    default: null,
  },
  recipientName: {
    type: String,
    default: '',
  },
  isDirect: {
    type: Boolean,
    default: false,
    index: true,
  },
  createdAt: {
    type: Date,
    default: Date.now,
  },
});

module.exports = mongoose.model('ChatMessage', ChatMessageSchema);
