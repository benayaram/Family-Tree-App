const express = require('express');
const router = express.Router();
const Edit = require('../models/Edit');
const auth = require('../middleware/auth');
const admin = require('../middleware/admin');

// @route   POST api/edits
// @desc    Submit a correction suggestion (Viewer/User)
// @access  Private
router.post('/', auth, async (req, res) => {
  const { profileId, correctionText } = req.body;

  if (!profileId || !correctionText) {
    return res.status(400).json({ msg: 'Please provide profileId and correctionText' });
  }

  try {
    const newEdit = new Edit({
      familyId: req.user.familyId,
      profileId,
      submittedBy: req.user.id,
      submittedByName: req.user.name,
      correctionText,
    });

    const edit = await newEdit.save();
    res.json(edit);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   GET api/edits
// @desc    Get all suggestions for the family (Admin only)
// @access  Private
router.get('/', [auth, admin], async (req, res) => {
  try {
    const edits = await Edit.find({ familyId: req.user.familyId, status: 'Pending' })
      .populate('profileId', 'name')
      .sort({ createdAt: -1 });
    res.json(edits);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   PUT api/edits/:id/resolve
// @desc    Resolve a suggestion (Admin only)
// @access  Private
router.put('/:id/resolve', [auth, admin], async (req, res) => {
  try {
    let edit = await Edit.findById(req.params.id);

    if (!edit) return res.status(404).json({ msg: 'Suggestion not found' });

    if (edit.familyId !== req.user.familyId) {
      return res.status(401).json({ msg: 'Not authorized' });
    }

    edit.status = 'Resolved';
    await edit.save();

    res.json({ msg: 'Suggestion resolved', edit });
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

module.exports = router;
