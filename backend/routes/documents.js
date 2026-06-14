const express = require('express');
const router = express.Router();
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const cloudinary = require('cloudinary').v2;
const Document = require('../models/Document');
const auth = require('../middleware/auth');
const admin = require('../middleware/admin');
const Admin = require('../models/Admin');

// Ensure uploads folder exists for local storage fallback
const uploadsDir = path.join(__dirname, '..', 'uploads');
if (!fs.existsSync(uploadsDir)) {
  fs.mkdirSync(uploadsDir, { recursive: true });
}

// Multer Disk Storage config
const storage = multer.diskStorage({
  destination: function (req, file, cb) {
    cb(null, uploadsDir);
  },
  filename: function (req, file, cb) {
    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
    cb(null, file.fieldname + '-' + uniqueSuffix + path.extname(file.originalname));
  }
});

const upload = multer({ storage: storage });

// Configure Cloudinary if credentials exist
const isCloudinaryConfigured = 
  process.env.CLOUDINARY_CLOUD_NAME && 
  process.env.CLOUDINARY_API_KEY && 
  process.env.CLOUDINARY_API_SECRET;

if (isCloudinaryConfigured) {
  cloudinary.config({
    cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
    api_key: process.env.CLOUDINARY_API_KEY,
    api_secret: process.env.CLOUDINARY_API_SECRET
  });
  console.log('Cloudinary storage helper initialized.');
} else {
  console.log('No Cloudinary credentials found. Using local uploads directory.');
}

// Helper function to upload file (handles Cloudinary upload and local deletion, or returns local static path)
async function handleFileUpload(file) {
  if (isCloudinaryConfigured) {
    try {
      const result = await cloudinary.uploader.upload(file.path, {
        resource_type: 'auto', // Handles both images, PDFs, audio, etc.
        folder: 'family_tree_hub'
      });
      // Delete local file after upload
      fs.unlinkSync(file.path);
      return result.secure_url;
    } catch (error) {
      console.error('Cloudinary upload error:', error);
      // Fallback to local url if Cloudinary fails
    }
  }
  // Local fallback: return local relative URL
  const serverUrl = process.env.SERVER_URL || '';
  return `${serverUrl}/uploads/${file.filename}`;
}

// @route   POST api/documents/upload
// @desc    Upload a file (general: images, PDFs, audio)
// @access  Private
router.post('/upload', auth, upload.single('file'), async (req, res) => {
  if (!req.file) {
    return res.status(400).json({ msg: 'No file uploaded' });
  }

  try {
    const fileUrl = await handleFileUpload(req.file);
    res.json({ url: fileUrl, title: req.file.originalname, type: req.file.mimetype });
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error during upload');
  }
});

// @route   POST api/documents
// @desc    Save document metadata associated with a profile
// @access  Private
router.post('/', auth, async (req, res) => {
  const { profileId, cloudinaryUrl, title, type } = req.body;

  if (!profileId || !cloudinaryUrl || !title || !type) {
    return res.status(400).json({ msg: 'Please enter all fields' });
  }

  try {
    const newDoc = new Document({
      familyId: req.user.familyId,
      profileId,
      cloudinaryUrl,
      title,
      type,
      uploadedBy: req.user.id
    });

    const doc = await newDoc.save();
    res.json(doc);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error saving document');
  }
});

// @route   GET api/documents/profile/:profileId
// @desc    Get all documents for a profile
// @access  Private
router.get('/profile/:profileId', auth, async (req, res) => {
  try {
    const docs = await Document.find({
      familyId: req.user.familyId,
      profileId: req.params.profileId
    }).sort({ createdAt: -1 });

    res.json(docs);
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

// @route   DELETE api/documents/:id
// @desc    Delete document
// @access  Private
router.delete('/:id', auth, async (req, res) => {
  try {
    const doc = await Document.findById(req.params.id);

    if (!doc) return res.status(404).json({ msg: 'Document not found' });

    // Verify authorized
    if (doc.familyId !== req.user.familyId) {
      return res.status(401).json({ msg: 'Not authorized' });
    }

    // Verify ownership or admin
    const isAdmin = await Admin.findOne({ email: req.user.email.toLowerCase().trim() });
    if (doc.uploadedBy && doc.uploadedBy.toString() !== req.user.id && !isAdmin) {
      return res.status(401).json({ msg: 'Not authorized to delete this document' });
    }

    // Delete model
    await Document.findByIdAndDelete(req.params.id);

    // Note: If Cloudinary integration is fully active, we can also delete it from Cloudinary by extracting the public_id
    // But since this is a zero-budget project, simple DB cleanup is standard unless asked.

    res.json({ msg: 'Document removed' });
  } catch (err) {
    console.error(err.message);
    res.status(500).send('Server Error');
  }
});

module.exports = router;
// Export helper to use elsewhere (e.g. upload voice notes in chat)
module.exports.handleFileUpload = handleFileUpload;
module.exports.upload = upload;
