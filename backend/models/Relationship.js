const mongoose = require('mongoose');

const RelationshipSchema = new mongoose.Schema({
  familyId: {
    type: String,
    required: true,
    index: true,
  },
  sourceId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Profile',
    required: true,
  },
  targetId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Profile',
    required: true,
  },
  relationType: {
    type: String,
    enum: ['parent-child', 'spouse', 'sibling'],
    required: true,
  },
  createdAt: {
    type: Date,
    default: Date.now,
  },
});

module.exports = mongoose.model('Relationship', RelationshipSchema);
