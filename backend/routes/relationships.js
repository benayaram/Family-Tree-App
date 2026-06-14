const express = require('express');
const router = express.Router();
const Relationship = require('../models/Relationship');
const auth = require('../middleware/auth');
const admin = require('../middleware/admin');

// @route   GET api/relationships
// @desc    Get all family relationships
// @access  Private
router.get('/', auth, async (req, res) => {
  try {
    const relationships = await Relationship.find({ familyId: req.user.familyId });
    res.json(relationships);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   POST api/relationships
// @desc    Create a relationship
// @access  Private
router.post('/', [auth, admin], async (req, res) => {
  const { sourceId, targetId, relationType } = req.body;

  if (!sourceId || !targetId || !relationType) {
    return res.status(400).json({ msg: 'Please enter all fields' });
  }

  // Prevent self-relationship
  if (sourceId === targetId) {
    return res.status(400).json({ msg: 'A person cannot have a relationship with themselves' });
  }

  try {
    // Check if relationship already exists
    let existingRel = await Relationship.findOne({
      familyId: req.user.familyId,
      $or: [
        { sourceId, targetId, relationType },
        // For spouse and sibling relationships, check bidirectionally
        ...((relationType === 'spouse' || relationType === 'sibling') ? [{ sourceId: targetId, targetId: sourceId, relationType }] : [])
      ]
    });

    if (existingRel) {
      return res.status(400).json({ msg: 'Relationship already exists' });
    }

    const newRelationship = new Relationship({
      familyId: req.user.familyId,
      sourceId,
      targetId,
      relationType,
    });

    const relationship = await newRelationship.save();
    res.json(relationship);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   DELETE api/relationships/:id
// @desc    Delete a relationship
// @access  Private
router.delete('/:id', [auth, admin], async (req, res) => {
  try {
    const relationship = await Relationship.findById(req.params.id);

    if (!relationship) {
      return res.status(404).json({ msg: 'Relationship not found' });
    }

    // Check authority
    if (relationship.familyId !== req.user.familyId) {
      return res.status(401).json({ msg: 'Not authorized' });
    }

    await Relationship.findByIdAndDelete(req.params.id);
    res.json({ msg: 'Relationship removed' });
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

module.exports = router;
