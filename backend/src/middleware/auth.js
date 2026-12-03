const jwt = require('jsonwebtoken');
const { ObjectId } = require('mongodb');

/**
 * Issues a signed JWT for an authenticated Maxxi user.
 * @param {{ _id: ObjectId | string, email: string }} user
 */
function signAuthToken(user) {
  const secret = process.env.JWT_SECRET;
  if (!secret) {
    throw new Error('JWT_SECRET is missing in environment configuration.');
  }

  return jwt.sign(
    {
      sub: user._id.toString(),
      email: user.email,
    },
    secret,
    { expiresIn: process.env.JWT_EXPIRES_IN || '30d' }
  );
}

/**
 * Express middleware enforcing a valid Bearer JWT and binding req.userId.
 */
function requireAuth(req, res, next) {
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) {
    return res.status(401).json({
      error: 'Authentication required. Please log in again.',
    });
  }

  const token = header.slice('Bearer '.length).trim();
  const secret = process.env.JWT_SECRET;
  if (!secret) {
    return res.status(500).json({ error: 'Server auth configuration error.' });
  }

  try {
    const payload = jwt.verify(token, secret);
    if (!payload.sub || !ObjectId.isValid(payload.sub)) {
      return res.status(401).json({ error: 'Invalid authentication token.' });
    }
    req.userId = new ObjectId(payload.sub);
    req.userEmail = payload.email;
    return next();
  } catch (err) {
    const message =
      err.name === 'TokenExpiredError'
        ? 'Your session has expired. Please log in again.'
        : 'Invalid or tampered session token.';
    return res.status(401).json({ error: message });
  }
}

module.exports = {
  signAuthToken,
  requireAuth,
};
