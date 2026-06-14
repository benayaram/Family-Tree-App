const express = require('express');
const router = express.Router();
const Profile = require('../models/Profile');
const Relationship = require('../models/Relationship');
const Note = require('../models/Note');
const Document = require('../models/Document');
const auth = require('../middleware/auth');
const admin = require('../middleware/admin');

// @route   GET api/profiles
// @desc    Get all family profiles
// @access  Private
router.get('/', auth, async (req, res) => {
  try {
    const profiles = await Profile.find({ familyId: req.user.familyId }).sort({ createdAt: -1 });
    res.json(profiles);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   GET api/profiles/:id
// @desc    Get profile by ID
// @access  Private
router.get('/:id', auth, async (req, res) => {
  try {
    const profile = await Profile.findById(req.id || req.params.id);
    if (!profile) {
      return res.status(404).json({ msg: 'Profile not found' });
    }
    if (profile.familyId !== req.user.familyId) {
      return res.status(401).json({ msg: 'Not authorized to view this profile' });
    }
    res.json(profile);
  } catch (err) {
    console.error(err.message);
    if (err.kind === 'ObjectId') {
      return res.status(404).json({ msg: 'Profile not found' });
    }
    res.status(500).send('Server Error');
  }
});

// @route   POST api/profiles
// @desc    Create a profile
// @access  Private
router.post('/', [auth, admin], async (req, res) => {
  const { name, bio, birthDate, deathDate, gender, cloudinaryPhotoUrl } = req.body;

  try {
    const newProfile = new Profile({
      familyId: req.user.familyId,
      name,
      bio,
      birthDate: birthDate ? new Date(birthDate) : null,
      deathDate: deathDate ? new Date(deathDate) : null,
      gender,
      cloudinaryPhotoUrl,
      createdBy: req.user.id,
    });

    const profile = await newProfile.save();
    res.json(profile);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   PUT api/profiles/:id
// @desc    Update a profile
// @access  Private
router.put('/:id', [auth, admin], async (req, res) => {
  const { name, bio, birthDate, deathDate, gender, cloudinaryPhotoUrl } = req.body;

  const profileFields = {};
  if (name !== undefined) profileFields.name = name;
  if (bio !== undefined) profileFields.bio = bio;
  if (birthDate !== undefined) profileFields.birthDate = birthDate ? new Date(birthDate) : null;
  if (deathDate !== undefined) profileFields.deathDate = deathDate ? new Date(deathDate) : null;
  if (gender !== undefined) profileFields.gender = gender;
  if (cloudinaryPhotoUrl !== undefined) profileFields.cloudinaryPhotoUrl = cloudinaryPhotoUrl;

  try {
    let profile = await Profile.findById(req.params.id);

    if (!profile) return res.status(404).json({ msg: 'Profile not found' });

    // Make sure user owns profile
    if (profile.familyId !== req.user.familyId) {
      return res.status(401).json({ msg: 'Not authorized' });
    }

    profile = await Profile.findByIdAndUpdate(
      req.params.id,
      { $set: profileFields },
      { new: true }
    );

    res.json(profile);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   DELETE api/profiles/:id
// @desc    Delete a profile (and clean up relationships, notes, documents)
// @access  Private
router.delete('/:id', [auth, admin], async (req, res) => {
  try {
    const profile = await Profile.findById(req.params.id);

    if (!profile) return res.status(404).json({ msg: 'Profile not found' });

    // Make sure user owns profile
    if (profile.familyId !== req.user.familyId) {
      return res.status(401).json({ msg: 'Not authorized' });
    }

    // Delete profile
    await Profile.findByIdAndDelete(req.params.id);

    // Delete relationships involving this profile
    await Relationship.deleteMany({
      familyId: req.user.familyId,
      $or: [{ sourceId: req.params.id }, { targetId: req.params.id }],
    });

    // Delete notes involving this profile
    await Note.deleteMany({
      familyId: req.user.familyId,
      profileId: req.params.id,
    });

    // Delete documents involving this profile
    await Document.deleteMany({
      familyId: req.user.familyId,
      profileId: req.params.id,
    });

    res.json({ msg: 'Profile and all associated data deleted' });
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   PUT api/profiles/:id/invite-code
// @desc    Set or update invite/security code for an unlinked profile (Admin only)
// @access  Private (Admin)
router.put('/:id/invite-code', [auth, admin], async (req, res) => {
  const { inviteCode } = req.body;

  try {
    let profile = await Profile.findById(req.params.id);

    if (!profile) return res.status(404).json({ msg: 'Profile not found' });

    if (profile.familyId !== req.user.familyId) {
      return res.status(401).json({ msg: 'Not authorized' });
    }

    profile.inviteCode = (inviteCode || '').trim();
    await profile.save();

    res.json(profile);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

module.exports = router;
