const express = require('express');
const { getDb } = require('../config/db');
const { requireAuth } = require('../middleware/auth');
const { loadFullUserState, sanitizeUser } = require('../services/userState');

const router = express.Router();

const VALID_CATEGORIES = new Set([
  'chest_triceps',
  'back_biceps',
  'shoulder_cardio',
  'legs_forearms',
]);

router.use(requireAuth);

/**
 * GET /api/state
 * Returns the authenticated user's full cloud state scoped by req.userId.
 */
router.get('/state', async (req, res, next) => {
  try {
    const db = getDb();
    const state = await loadFullUserState(db, req.userId);
    if (!state) {
      return res.status(404).json({ error: 'User account not found.' });
    }
    return res.status(200).json(state);
  } catch (err) {
    return next(err);
  }
});

/**
 * POST /api/workouts
 * Body: { category, dateString, timestamp, notes, streakCount }
 * Enforces strictly one completion per user per dateString.
 */
router.post('/workouts', async (req, res, next) => {
  try {
    const db = getDb();
    const category = typeof req.body?.category === 'string' ? req.body.category.trim() : '';
    const dateString = typeof req.body?.dateString === 'string' ? req.body.dateString.trim() : '';
    const timestamp =
      typeof req.body?.timestamp === 'string' && req.body.timestamp.trim()
        ? req.body.timestamp.trim()
        : new Date().toISOString();
    const notes = typeof req.body?.notes === 'string' ? req.body.notes.trim() : null;

    if (!VALID_CATEGORIES.has(category)) {
      return res.status(400).json({ error: 'Invalid workout category.' });
    }
    if (!/^\d{4}-\d{2}-\d{2}$/.test(dateString)) {
      return res.status(400).json({ error: 'dateString must use YYYY-MM-DD format.' });
    }

    const workoutsCol = db.collection('workouts');
    const existing = await workoutsCol.findOne({ userId: req.userId, dateString });

    if (existing) {
      const state = await loadFullUserState(db, req.userId);
      return res.status(200).json({
        alreadyCompleted: true,
        workout: {
          id: existing._id.toString(),
          category: existing.category,
          date_string: existing.dateString,
          timestamp: existing.timestamp,
          notes: existing.notes || null,
        },
        state,
      });
    }

    const now = new Date();
    const doc = {
      userId: req.userId,
      category,
      dateString,
      timestamp,
      notes,
      createdAt: now,
    };

    try {
      const insertRes = await workoutsCol.insertOne(doc);
      doc._id = insertRes.insertedId;
    } catch (err) {
      if (err && err.code === 11000) {
        const dup = await workoutsCol.findOne({ userId: req.userId, dateString });
        const state = await loadFullUserState(db, req.userId);
        return res.status(200).json({
          alreadyCompleted: true,
          workout: dup
            ? {
                id: dup._id.toString(),
                category: dup.category,
                date_string: dup.dateString,
                timestamp: dup.timestamp,
                notes: dup.notes || null,
              }
            : null,
          state,
        });
      }
      throw err;
    }

    const usersCol = db.collection('users');
    const userDoc = await usersCol.findOne({ _id: req.userId });
    const requestedStreak =
      typeof req.body?.streakCount === 'number' && Number.isFinite(req.body.streakCount)
        ? Math.max(1, Math.floor(req.body.streakCount))
        : (userDoc?.streakCount ?? 0) + 1;

    await usersCol.updateOne(
      { _id: req.userId },
      {
        $set: {
          streakCount: requestedStreak,
          lastCompletedDate: dateString,
          checkInCycleStartDate: userDoc?.checkInCycleStartDate || dateString,
          updatedAt: now,
        },
      }
    );

    const state = await loadFullUserState(db, req.userId);
    return res.status(201).json({
      alreadyCompleted: false,
      workout: {
        id: doc._id.toString(),
        category: doc.category,
        date_string: doc.dateString,
        timestamp: doc.timestamp,
        notes: doc.notes,
      },
      state,
    });
  } catch (err) {
    return next(err);
  }
});

/**
 * PUT /api/exercise-sets/:categoryId
 * Body: { exercises: { [exerciseId]: string[] } }
 */
router.put('/exercise-sets/:categoryId', async (req, res, next) => {
  try {
    const db = getDb();
    const categoryId = req.params.categoryId;
    if (!VALID_CATEGORIES.has(categoryId)) {
      return res.status(400).json({ error: 'Invalid workout category ID.' });
    }

    const rawExercises = req.body?.exercises;
    if (!rawExercises || typeof rawExercises !== 'object' || Array.isArray(rawExercises)) {
      return res.status(400).json({ error: 'exercises must be an object map.' });
    }

    const sanitizedExercises = {};
    for (const [exId, sets] of Object.entries(rawExercises)) {
      if (typeof exId === 'string' && Array.isArray(sets)) {
        sanitizedExercises[exId] = sets.map((s) => String(s));
      }
    }

    const rawHistory = req.body?.history;
    const setPayload = {
      userId: req.userId,
      categoryId,
      exercises: sanitizedExercises,
      updatedAt: new Date(),
    };
    if (rawHistory && typeof rawHistory === 'object' && !Array.isArray(rawHistory)) {
      const sanitizedHistory = {};
      for (const [exId, entries] of Object.entries(rawHistory)) {
        if (typeof exId === 'string' && Array.isArray(entries)) {
          sanitizedHistory[exId] = entries.slice(-24);
        }
      }
      setPayload.history = sanitizedHistory;
    }

    const now = setPayload.updatedAt;
    await db.collection('exercise_sets').updateOne(
      { userId: req.userId, categoryId },
      { $set: setPayload },
      { upsert: true }
    );

    return res.status(200).json({
      categoryId,
      exercises: sanitizedExercises,
      updatedAt: now.toISOString(),
    });
  } catch (err) {
    return next(err);
  }
});

/**
 * POST /api/checkins
 * Body: { dateString, timestamp, weightValue, weightUnit, weightSource, bodyPhotoPath, scalePhotoPath, notes, streakAtCheckIn }
 */
router.post('/checkins', async (req, res, next) => {
  try {
    const db = getDb();
    const dateString = typeof req.body?.dateString === 'string' ? req.body.dateString.trim() : '';
    const timestamp =
      typeof req.body?.timestamp === 'string' && req.body.timestamp.trim()
        ? req.body.timestamp.trim()
        : new Date().toISOString();
    const weightValue = Number(req.body?.weightValue);
    const weightUnit = req.body?.weightUnit === 'lbs' ? 'lbs' : 'kg';
    const weightSource = typeof req.body?.weightSource === 'string' ? req.body.weightSource : 'manual';
    const bodyPhotoPath =
      typeof req.body?.bodyPhotoPath === 'string' ? req.body.bodyPhotoPath : '';
    const scalePhotoPath =
      typeof req.body?.scalePhotoPath === 'string' ? req.body.scalePhotoPath : null;
    const notes = typeof req.body?.notes === 'string' ? req.body.notes.trim() : null;
    const streakAtCheckIn =
      typeof req.body?.streakAtCheckIn === 'number' && Number.isFinite(req.body.streakAtCheckIn)
        ? Math.max(0, Math.floor(req.body.streakAtCheckIn))
        : 0;

    if (!/^\d{4}-\d{2}-\d{2}$/.test(dateString)) {
      return res.status(400).json({ error: 'dateString must use YYYY-MM-DD format.' });
    }
    if (!Number.isFinite(weightValue) || weightValue <= 0) {
      return res.status(400).json({ error: 'A valid positive weightValue is required.' });
    }
    if (!bodyPhotoPath) {
      return res.status(400).json({ error: 'bodyPhotoPath is required.' });
    }

    const now = new Date();
    const doc = {
      userId: req.userId,
      dateString,
      timestamp,
      weightValue,
      weightUnit,
      weightSource,
      bodyPhotoPath,
      scalePhotoPath,
      notes,
      streakAtCheckIn,
      createdAt: now,
    };

    const insertRes = await db.collection('weekly_checkins').insertOne(doc);
    await db.collection('users').updateOne(
      { _id: req.userId },
      {
        $set: {
          lastWeeklyCheckInDate: dateString,
          checkInCycleStartDate: dateString,
          updatedAt: now,
        },
      }
    );

    const state = await loadFullUserState(db, req.userId);
    return res.status(201).json({
      checkIn: {
        id: insertRes.insertedId.toString(),
        date_string: doc.dateString,
        timestamp: doc.timestamp,
        weight_value: doc.weightValue,
        weight_unit: doc.weightUnit,
        weight_source: doc.weightSource,
        body_photo_path: doc.bodyPhotoPath,
        scale_photo_path: doc.scalePhotoPath,
        notes: doc.notes,
        streak_at_checkin: doc.streakAtCheckIn,
      },
      state,
    });
  } catch (err) {
    return next(err);
  }
});

/**
 * PUT /api/preferences
 * Body: { escalationStartHour?, hourlyNotificationsEnabled?, streakCount?, lastCompletedDate?, checkInCycleStartDate?, lastWeeklyCheckInDate? }
 */
router.put('/preferences', async (req, res, next) => {
  try {
    const db = getDb();
    const updates = { updatedAt: new Date() };

    if (typeof req.body?.escalationStartHour === 'number') {
      const hr = Math.floor(req.body.escalationStartHour);
      if (hr < 12 || hr > 20) {
        return res.status(400).json({ error: 'escalationStartHour must be between 12 and 20.' });
      }
      updates.escalationStartHour = hr;
    }

    if (typeof req.body?.hourlyNotificationsEnabled === 'boolean') {
      updates.hourlyNotificationsEnabled = req.body.hourlyNotificationsEnabled;
    }

    if (typeof req.body?.streakCount === 'number' && Number.isFinite(req.body.streakCount)) {
      updates.streakCount = Math.max(0, Math.floor(req.body.streakCount));
    }

    if (typeof req.body?.lastCompletedDate === 'string' || req.body?.lastCompletedDate === null) {
      updates.lastCompletedDate = req.body.lastCompletedDate;
    }

    if (typeof req.body?.checkInCycleStartDate === 'string' || req.body?.checkInCycleStartDate === null) {
      updates.checkInCycleStartDate = req.body.checkInCycleStartDate;
    }

    if (typeof req.body?.lastWeeklyCheckInDate === 'string' || req.body?.lastWeeklyCheckInDate === null) {
      updates.lastWeeklyCheckInDate = req.body.lastWeeklyCheckInDate;
    }

    const result = await db.collection('users').findOneAndUpdate(
      { _id: req.userId },
      { $set: updates },
      { returnDocument: 'after' }
    );

    if (!result) {
      return res.status(404).json({ error: 'User account not found.' });
    }

    return res.status(200).json({ user: sanitizeUser(result) });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
