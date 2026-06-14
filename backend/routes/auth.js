const express = require('express');
const router = express.Router();
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const Admin = require('../models/Admin');
const auth = require('../middleware/auth');
const admin = require('../middleware/admin');

// Generate unique Family ID: FAM-YYYYMM-XXXX
function generateFamilyId() {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  let result = 'FAM-';
  for (let i = 0; i < 6; i++) {
    result += chars.charAt(Math.floor(Math.random() * chars.length));
  }
  return result;
}

// @route   POST api/auth/register
// @desc    Register a user
// @access  Public
router.post('/register', async (req, res) => {
  const { name, email, password, familyId, profileId, inviteCode, passcode } = req.body;

  try {
    let user = await User.findOne({ email });

    if (user) {
      return res.status(400).json({ msg: 'User already exists' });
    }

    const Profile = require('../models/Profile');
    const Family = require('../models/Family');
    let profile = null;
    let finalFamilyId = familyId ? familyId.trim().toUpperCase() : '';

    if (familyId && familyId.trim()) {
      // Joining existing family
      const familyRecord = await Family.findOne({ familyId: finalFamilyId });
      if (!familyRecord) {
        return res.status(400).json({ msg: 'Family Tree not found.' });
      }
      if (familyRecord.passcode !== (passcode || '').trim()) {
        return res.status(400).json({ msg: 'Invalid 6-digit family join passcode.' });
      }

      if (!profileId) {
        return res.status(400).json({ msg: 'Please select a profile to claim.' });
      }
      profile = await Profile.findById(profileId);
      if (!profile) {
        return res.status(400).json({ msg: 'Selected profile not found.' });
      }
      if (profile.familyId !== finalFamilyId) {
        return res.status(400).json({ msg: 'Selected profile does not belong to this family.' });
      }
      if (profile.linkedUserId) {
        return res.status(400).json({ msg: 'Selected profile is already linked to another account.' });
      }
      // Verify inviteCode matches
      const dbCode = (profile.inviteCode || '').trim();
      const userCode = (inviteCode || '').trim();
      if (dbCode !== userCode) {
        return res.status(400).json({ msg: 'Invalid profile security code. Please check with your family admin.' });
      }
    } else {
      // Creating a new family tree
      finalFamilyId = generateFamilyId();
      if (!passcode || passcode.trim().length !== 6) {
        return res.status(400).json({ msg: 'A 6-digit family passcode is required to create a tree.' });
      }
    }

    user = new User({
      name,
      email,
      password,
      familyId: finalFamilyId,
    });

    const salt = await bcrypt.genSalt(10);
    user.password = await bcrypt.hash(password, salt);

    await user.save();

    // Link profile or create a new one
    if (profile) {
      profile.linkedUserId = user.id;
      await profile.save();
      user.profileId = profile.id;
      await user.save();
    } else {
      // Create new root profile for new family tree
      profile = new Profile({
        familyId: user.familyId,
        name: user.name,
        gender: 'Other',
        linkedUserId: user.id,
        bio: 'Family Tree Founder.',
      });
      await profile.save();
      user.profileId = profile.id;
      await user.save();

      // Create Family document
      const newFamily = new Family({
        familyId: user.familyId,
        adminUserId: user.id,
        passcode: passcode.trim(),
      });
      await newFamily.save();

      // Creator is always admin for their new family tree
      const adminExists = await Admin.findOne({ email: email.toLowerCase().trim() });
      if (!adminExists) {
        const newAdmin = new Admin({ email: email.toLowerCase().trim() });
        await newAdmin.save();
      }
    }

    // Determine role
    const adminExists = await Admin.findOne({ email: email.toLowerCase().trim() });
    const role = adminExists ? 'admin' : 'user';

    const payload = {
      user: {
        id: user.id,
        name: user.name,
        email: user.email,
        familyId: user.familyId,
        profileId: user.profileId,
        role: role,
      },
    };

    jwt.sign(
      payload,
      process.env.JWT_SECRET || 'supersecretfamilytreekeychangeitinproduction',
      { expiresIn: 360000 },
      (err, token) => {
        if (err) throw err;
        res.json({ token, user: payload.user });
      }
    );
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server error');
  }
});


// @route   POST api/auth/login
// @desc    Authenticate user & get token
// @access  Public
router.post('/login', async (req, res) => {
  const { email, password } = req.body;

  try {
    let user = await User.findOne({ email });

    if (!user) {
      return res.status(400).json({ msg: 'Invalid Credentials' });
    }

    const isMatch = await bcrypt.compare(password, user.password);

    if (!isMatch) {
      return res.status(400).json({ msg: 'Invalid Credentials' });
    }

    const adminExists = await Admin.findOne({ email: email.toLowerCase().trim() });
    const role = adminExists ? 'admin' : 'user';

    const payload = {
      user: {
        id: user.id,
        name: user.name,
        email: user.email,
        familyId: user.familyId,
        profileId: user.profileId || null,
        role: role,
      },
    };

    jwt.sign(
      payload,
      process.env.JWT_SECRET || 'supersecretfamilytreekeychangeitinproduction',
      { expiresIn: 360000 },
      (err, token) => {
        if (err) throw err;
        res.json({ token, user: payload.user });
      }
    );
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server error');
  }
});

// @route   GET api/auth/me
// @desc    Get logged in user
// @access  Private
router.get('/me', auth, async (req, res) => {
  try {
    const user = await User.findById(req.user.id).select('-password').lean();
    if (!user) {
      return res.status(404).json({ msg: 'User not found' });
    }
    const adminExists = await Admin.findOne({ email: user.email });
    user.role = adminExists ? 'admin' : 'user';
    res.json(user);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server error');
  }
});

// @route   POST api/auth/toggle-admin
// @desc    Toggle admin status for a user (Admin only)
// @access  Private
router.post('/toggle-admin', [auth, admin], async (req, res) => {
  const { email } = req.body;
  if (!email) {
    return res.status(400).json({ msg: 'Please provide user email' });
  }

  try {
    const targetEmail = email.toLowerCase().trim();
    let adminRecord = await Admin.findOne({ email: targetEmail });

    if (adminRecord) {
      // Demote target user
      await Admin.findOneAndDelete({ email: targetEmail });
      return res.json({ role: 'user', msg: `Admin role disabled for ${targetEmail}` });
    } else {
      // Promote target user
      const newAdmin = new Admin({ email: targetEmail });
      await newAdmin.save();
      return res.json({ role: 'admin', msg: `Admin role enabled for ${targetEmail}` });
    }
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server error');
  }
});

// @route   POST api/auth/fcm-token
// @desc    Update user FCM token for push notifications
// @access  Private
router.post('/fcm-token', auth, async (req, res) => {
  const { fcmToken } = req.body;

  try {
    const user = await User.findById(req.user.id);
    if (!user) {
      return res.status(404).json({ msg: 'User not found' });
    }

    user.fcmToken = fcmToken || '';
    await user.save();

    res.json({ msg: 'FCM token updated successfully' });
  } catch (err) {
    console.error('FCM token error:', err.message);
    res.status(500).send('Server error');
  }
});

// @route   GET api/auth/unlinked-profiles/:familyId
// @desc    Get all profiles in a family that are not linked to a user account
// @access  Public
router.get('/unlinked-profiles/:familyId', async (req, res) => {
  try {
    const Profile = require('../models/Profile');
    const profiles = await Profile.find({
      familyId: req.params.familyId.toUpperCase().trim(),
      linkedUserId: null
    }).select('name');
    res.json(profiles);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server error');
  }
});

// @route   POST api/auth/verify-family
// @desc    Verify family ID and passcode, returning unclaimed profiles if valid
// @access  Public
router.post('/verify-family', async (req, res) => {
  const { familyId, passcode } = req.body;
  if (!familyId || !passcode) {
    return res.status(400).json({ msg: 'Please provide familyId and passcode' });
  }

  try {
    const Family = require('../models/Family');
    const Profile = require('../models/Profile');

    const cleanFamilyId = familyId.toUpperCase().trim();
    const familyRecord = await Family.findOne({ familyId: cleanFamilyId });

    if (!familyRecord) {
      return res.status(404).json({ msg: 'Family Tree not found' });
    }

    if (familyRecord.passcode !== passcode.trim()) {
      return res.status(400).json({ msg: 'Invalid 6-digit family passcode' });
    }

    // Passcode matches, return unclaimed profiles in this family
    const profiles = await Profile.find({
      familyId: cleanFamilyId,
      linkedUserId: null
    }).select('name');

    res.json({ success: true, profiles });
  } catch (err) {
    console.error('Verify family error:', err.message);
    res.status(500).send('Server error');
  }
});

// @route   GET api/auth/family-info
// @desc    Get family info including code and passcode
// @access  Private
router.get('/family-info', auth, async (req, res) => {
  try {
    const Family = require('../models/Family');
    const family = await Family.findOne({ familyId: req.user.familyId });
    if (!family) {
      return res.status(404).json({ msg: 'Family not found' });
    }
    res.json(family);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server error');
  }
});

// @route   PUT api/auth/family-passcode
// @desc    Update 6-digit family join passcode
// @access  Private (Admin only)
router.put('/family-passcode', [auth, admin], async (req, res) => {
  const { passcode } = req.body;
  if (!passcode || passcode.trim().length !== 6) {
    return res.status(400).json({ msg: 'Passcode must be exactly 6 digits' });
  }

  try {
    const Family = require('../models/Family');
    const family = await Family.findOne({ familyId: req.user.familyId });
    if (!family) {
      return res.status(404).json({ msg: 'Family not found' });
    }
    family.passcode = passcode.trim();
    await family.save();
    res.json({ msg: 'Passcode updated successfully', passcode: family.passcode });
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server error');
  }
});

module.exports = router;

