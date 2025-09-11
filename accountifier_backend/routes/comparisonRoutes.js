const express = require('express');
const router = express.Router();
const { getComparisonPDF } = require('../controllers/comparisonController');
const auth = require('../middleware/auth'); // Import the middleware

// Apply authentication middleware to the route
router.get('/pdf', auth, getComparisonPDF);

module.exports = router;