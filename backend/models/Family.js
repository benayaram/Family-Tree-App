const mongoose = require('mongoose');

const FamilySchema = new mongoose.Schema({
  familyId: {
    type: String,
    required: true,
    unique: true,
    uppercase: true,
    trim: true,
  },
  adminUserId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true,
  },
  passcode: {
    type: String,
    required: true, // 6-digit passcode needed to join
  },
  createdAt: {
    type: Date,
    default: Date.now,
  },
});

module.exports = mongoose.model('Family', FamilySchema);
