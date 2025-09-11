// middleware/auth.js
const admin = require('../config/firebase');

const auth = async (req, res, next) => {
  try {
    // 1. Get the token from the request header
    const idToken = req.headers.authorization?.split('Bearer ')[1];

    if (!idToken) {
      return res.status(401).json({ message: 'Authorization token not found.' });
    }

    // 2. Verify the token using Firebase Admin SDK
    const decodedToken = await admin.auth().verifyIdToken(idToken);
    
    // 3. Attach the authenticated user to the request object
    req.user = decodedToken;
    
    // 4. Proceed to the next middleware or route handler
    next();
  } catch (error) {
    // Handle specific Firebase Admin errors
    if (error.code === 'auth/id-token-expired') {
      return res.status(401).json({ message: 'Authentication token has expired.' });
    }
    
    // Handle other errors
    res.status(401).json({ message: 'Authentication failed.' });
  }
};

module.exports = auth;