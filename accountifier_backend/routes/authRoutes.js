// routes/authRoutes.js
const express = require('express');
const jwt = require('jsonwebtoken');
const router = express.Router();

// Test login route (no password, just for testing)
router.post('/login', (req, res) => {
  const user = { id: 1, name: 'Ashir' }; // fake user
  const token = jwt.sign(user, process.env.JWT_SECRET || 'mysecretkey', {
    expiresIn: '1h',
  });
  res.json({ token });
});

module.exports = router;
