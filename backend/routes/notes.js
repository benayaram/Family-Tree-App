const express = require('express');
const router = express.Router();
const Note = require('../models/Note');
const auth = require('../middleware/auth');
const admin = require('../middleware/admin');
const Admin = require('../models/Admin');

// @route   GET api/notes/profile/:profileId
// @desc    Get all notes for a specific profile
// @access  Private
router.get('/profile/:profileId', auth, async (req, res) => {
  try {
    const notes = await Note.find({
      familyId: req.user.familyId,
      profileId: req.params.profileId
    }).sort({ createdAt: -1 });

    res.json(notes);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   POST api/notes
// @desc    Create a memory note
// @access  Private
router.post('/', auth, async (req, res) => {
  const { profileId, content } = req.body;

  if (!profileId || !content) {
    return res.status(400).json({ msg: 'Please enter all fields' });
  }

  try {
    const newNote = new Note({
      familyId: req.user.familyId,
      profileId,
      authorId: req.user.id,
      authorName: req.user.name,
      content,
    });

    const note = await newNote.save();
    res.json(note);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   PUT api/notes/:id
// @desc    Update a memory note
// @access  Private
router.put('/:id', auth, async (req, res) => {
  const { content } = req.body;

  try {
    let note = await Note.findById(req.params.id);

    if (!note) return res.status(404).json({ msg: 'Note not found' });

    // Verify authorized
    if (note.familyId !== req.user.familyId) {
      return res.status(401).json({ msg: 'Not authorized' });
    }

    // Check if the user is the author or an admin
    const isAdmin = await Admin.findOne({ email: req.user.email.toLowerCase().trim() });
    if (note.authorId.toString() !== req.user.id && !isAdmin) {
      return res.status(401).json({ msg: 'Only the author or an admin can edit this memory note' });
    }

    note = await Note.findByIdAndUpdate(
      req.params.id,
      { $set: { content } },
      { new: true }
    );

    res.json(note);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   DELETE api/notes/:id
// @desc    Delete a memory note
// @access  Private
router.delete('/:id', auth, async (req, res) => {
  try {
    const note = await Note.findById(req.params.id);

    if (!note) return res.status(404).json({ msg: 'Note not found' });

    // Verify authorized
    if (note.familyId !== req.user.familyId) {
      return res.status(401).json({ msg: 'Not authorized' });
    }

    // Check if the user is the author or an admin
    const isAdmin = await Admin.findOne({ email: req.user.email.toLowerCase().trim() });
    if (note.authorId.toString() !== req.user.id && !isAdmin) {
      return res.status(401).json({ msg: 'Only the author or an admin can delete this memory note' });
    }

    await Note.findByIdAndDelete(req.params.id);
    res.json({ msg: 'Note removed' });
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

module.exports = router;
