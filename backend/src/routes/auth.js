const crypto = require('crypto');
const express = require('express');
const bcrypt = require('bcryptjs');
const { OAuth2Client } = require('google-auth-library');
const { getDb } = require('../config/db');
const { requireAuth, signAuthToken } = require('../middleware/auth');
const { sanitizeUser, loadFullUserState } = require('../services/userState');

const router = express.Router();

const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const BCRYPT_ROUNDS = 10;

let cachedOAuthClient = null;
let googleVerifierOverride = null;

function setGoogleVerifierForTests(fn) {
  googleVerifierOverride = fn;
}

async function verifyGoogleIdToken(idToken, audience) {
  if (googleVerifierOverride) {
    return googleVerifierOverride(idToken, audience);
  }
  if (!cachedOAuthClient) {
    cachedOAuthClient = new OAuth2Client(audience);
  }
  const ticket = await cachedOAuthClient.verifyIdToken({
    idToken,
    audience,
  });
  return ticket.getPayload();
}

function normalizeEmail(raw) {
  return typeof raw === 'string' ? raw.trim().toLowerCase() : '';
}

/**
 * POST /api/auth/signup and POST /api/auth/register
 * Body: { name, email, password }
 */
async function handleSignUp(req, res, next) {
  try {
    const db = getDb();
    const name = typeof req.body?.name === 'string' ? req.body.name.trim() : '';
    const email = normalizeEmail(req.body?.email);
    const password = typeof req.body?.password === 'string' ? req.body.password : '';

    if (name.length < 2) {
      return res.status(400).json({
        error: 'Please enter your full name (at least 2 characters).',
      });
    }
    if (!EMAIL_REGEX.test(email)) {
      return res.status(400).json({
        error: 'Please enter a valid email address.',
      });
    }
    if (password.length < 8) {
      return res.status(400).json({
        error: 'Password must be at least 8 characters long.',
      });
    }

    const users = db.collection('users');
    const existing = await users.findOne({ email });
    if (existing) {
      return res.status(409).json({
        error: 'An account with this email already exists. Try logging in instead.',
      });
    }

    const now = new Date();
    const passwordHash = await bcrypt.hash(password, BCRYPT_ROUNDS);
    const newUser = {
      name,
      email,
      passwordHash,
      authProvider: 'local',
      googleSub: null,
      escalationStartHour: 16,
      hourlyNotificationsEnabled: false,
      streakCount: 0,
      lastCompletedDate: null,
      checkInCycleStartDate: null,
      lastWeeklyCheckInDate: null,
      createdAt: now,
      updatedAt: now,
    };

    const insertRes = await users.insertOne(newUser);
    newUser._id = insertRes.insertedId;

    const token = signAuthToken(newUser);
    const state = await loadFullUserState(db, newUser._id);

    return res.status(201).json({
      token,
      user: sanitizeUser(newUser),
      state,
    });
  } catch (err) {
    if (err && err.code === 11000) {
      return res.status(409).json({
        error: 'An account with this email already exists. Try logging in instead.',
      });
    }
    return next(err);
  }
}

router.post('/signup', handleSignUp);
router.post('/register', handleSignUp);

/**
 * POST /api/auth/login
 * Body: { email, password }
 */
router.post('/login', async (req, res, next) => {
  try {
    const db = getDb();
    const email = normalizeEmail(req.body?.email);
    const password = typeof req.body?.password === 'string' ? req.body.password : '';

    if (!EMAIL_REGEX.test(email)) {
      return res.status(400).json({ error: 'Please enter a valid email address.' });
    }
    if (!password) {
      return res.status(400).json({ error: 'Please enter your password.' });
    }

    const user = await db.collection('users').findOne({ email });
    if (!user) {
      return res.status(401).json({ error: 'Invalid email or password.' });
    }

    if (!user.passwordHash) {
      return res.status(401).json({
        error: 'This account uses Google Sign-In. Please continue with Google.',
      });
    }

    const isMatch = await bcrypt.compare(password, user.passwordHash);
    if (!isMatch) {
      return res.status(401).json({ error: 'Invalid email or password.' });
    }

    const token = signAuthToken(user);
    const state = await loadFullUserState(db, user._id);

    return res.status(200).json({
      token,
      user: sanitizeUser(user),
      state,
    });
  } catch (err) {
    return next(err);
  }
});

/**
 * POST /api/auth/google
 * Body: { idToken }
 * Verifies Google OAuth ID token via google-auth-library OAuth2Client.
 */
router.post('/google', async (req, res, next) => {
  try {
    const db = getDb();
    const idToken = typeof req.body?.idToken === 'string' ? req.body.idToken.trim() : '';
    if (!idToken) {
      return res.status(400).json({
        error: 'Google ID token is required to continue with Google.',
      });
    }

    const configuredClientId = (process.env.GOOGLE_CLIENT_ID || '').trim();
    if (!configuredClientId) {
      return res.status(500).json({
        error: 'Google authentication is not configured on the server.',
      });
    }

    let tokenInfo;
    try {
      tokenInfo = await verifyGoogleIdToken(idToken, configuredClientId);
    } catch (verifyErr) {
      const msg = String(verifyErr?.message || '');
      if (msg.toLowerCase().includes('audience') || msg.toLowerCase().includes('recipient')) {
        return res.status(401).json({ error: 'Google token audience mismatch.' });
      }
      return res.status(401).json({ error: 'Invalid or expired Google sign-in token.' });
    }

    if (!tokenInfo) {
      return res.status(401).json({ error: 'Invalid or expired Google sign-in token.' });
    }

    const email = normalizeEmail(tokenInfo.email);
    const emailVerified = tokenInfo.email_verified === true || tokenInfo.email_verified === 'true';
    if (!EMAIL_REGEX.test(email) || !emailVerified) {
      return res.status(401).json({ error: 'Google account email is not verified.' });
    }

    const users = db.collection('users');
    let user = await users.findOne({ email });
    const now = new Date();

    if (!user) {
      const displayName =
        typeof tokenInfo.name === 'string' && tokenInfo.name.trim().length >= 2
          ? tokenInfo.name.trim()
          : email.split('@')[0];

      const newUser = {
        name: displayName,
        email,
        passwordHash: null,
        authProvider: 'google',
        googleSub: tokenInfo.sub || null,
        escalationStartHour: 16,
        hourlyNotificationsEnabled: false,
        streakCount: 0,
        lastCompletedDate: null,
        checkInCycleStartDate: null,
        lastWeeklyCheckInDate: null,
        createdAt: now,
        updatedAt: now,
      };
      const insertRes = await users.insertOne(newUser);
      newUser._id = insertRes.insertedId;
      user = newUser;
    } else if (!user.googleSub && tokenInfo.sub) {
      await users.updateOne(
        { _id: user._id },
        { $set: { googleSub: tokenInfo.sub, updatedAt: now } }
      );
    }

    const token = signAuthToken(user);
    const state = await loadFullUserState(db, user._id);

    return res.status(200).json({
      token,
      user: sanitizeUser(user),
      state,
    });
  } catch (err) {
    return next(err);
  }
});

/**
 * POST /api/auth/forgot-password
 * Body: { email }
 * Stores a short-lived hashed 6-digit code in MongoDB (`password_resets`).
 */
router.post('/forgot-password', async (req, res, next) => {
  try {
    const db = getDb();
    const email = normalizeEmail(req.body?.email);
    if (!EMAIL_REGEX.test(email)) {
      return res.status(400).json({ error: 'Please enter a valid email address.' });
    }

    const user = await db.collection('users').findOne({ email });
    if (user) {
      const code = crypto.randomInt(100000, 999999).toString();
      const codeHash = await bcrypt.hash(code, 8);
      const expiresAt = new Date(Date.now() + 15 * 60 * 1000);

      await db.collection('password_resets').deleteMany({ email });
      await db.collection('password_resets').insertOne({
        userId: user._id,
        email,
        codeHash,
        expiresAt,
        createdAt: new Date(),
      });

      // Server-side log for local dev when SMTP delivery is not configured
      if (process.env.NODE_ENV !== 'production') {
        console.info(`[Maxxi Auth] Password reset code for ${email}: ${code} (expires in 15m)`);
      }
    }

    return res.status(200).json({
      message: 'If an account exists for that email, a 6-digit reset code has been issued.',
    });
  } catch (err) {
    return next(err);
  }
});

/**
 * POST /api/auth/reset-password
 * Body: { email, code, newPassword }
 */
router.post('/reset-password', async (req, res, next) => {
  try {
    const db = getDb();
    const email = normalizeEmail(req.body?.email);
    const code = typeof req.body?.code === 'string' ? req.body.code.trim() : '';
    const newPassword =
      typeof req.body?.newPassword === 'string' ? req.body.newPassword : '';

    if (!EMAIL_REGEX.test(email)) {
      return res.status(400).json({ error: 'Please enter a valid email address.' });
    }
    if (!/^\d{6}$/.test(code)) {
      return res.status(400).json({ error: 'Please enter the 6-digit reset code.' });
    }
    if (newPassword.length < 8) {
      return res.status(400).json({
        error: 'New password must be at least 8 characters long.',
      });
    }

    const resetDoc = await db.collection('password_resets').findOne({
      email,
      expiresAt: { $gt: new Date() },
    });

    if (!resetDoc) {
      return res.status(400).json({
        error: 'Invalid or expired reset code. Request a new one.',
      });
    }

    const validCode = await bcrypt.compare(code, resetDoc.codeHash);
    if (!validCode) {
      return res.status(400).json({
        error: 'Invalid or expired reset code. Request a new one.',
      });
    }

    const passwordHash = await bcrypt.hash(newPassword, BCRYPT_ROUNDS);
    await db.collection('users').updateOne(
      { _id: resetDoc.userId },
      { $set: { passwordHash, updatedAt: new Date() } }
    );
    await db.collection('password_resets').deleteMany({ email });

    return res.status(200).json({
      message: 'Password updated successfully. You can now log in.',
    });
  } catch (err) {
    return next(err);
  }
});

/**
 * GET /api/auth/me
 */
router.get('/me', requireAuth, async (req, res, next) => {
  try {
    const db = getDb();
    const user = await db.collection('users').findOne({ _id: req.userId });
    if (!user) {
      return res.status(404).json({ error: 'User account not found.' });
    }
    return res.status(200).json({ user: sanitizeUser(user) });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
module.exports.setGoogleVerifierForTests = setGoogleVerifierForTests;
