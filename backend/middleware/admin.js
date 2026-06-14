const Admin = require('../models/Admin');

module.exports = async function (req, res, next) {
  try {
    // req.user is populated by the auth middleware
    if (!req.user || !req.user.email) {
      return res.status(401).json({ msg: 'No token, authorization denied' });
    }

    // Check if the user's email is registered in the Admins collection
    const admin = await Admin.findOne({ email: req.user.email.toLowerCase().trim() });
    
    if (!admin) {
      return res.status(403).json({ msg: 'Access denied, admin role required' });
    }

    next();
  } catch (err) {
    console.error('Admin middleware error:', err.message);
    res.status(500).send('Server error');
  }
};
