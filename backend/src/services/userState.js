/**
 * Serializes user fields safe to send to clients (never exposing passwordHash).
 */
function sanitizeUser(userDoc) {
  if (!userDoc) return null;
  return {
    id: userDoc._id.toString(),
    name: userDoc.name,
    email: userDoc.email,
    authProvider: userDoc.authProvider || 'local',
    escalationStartHour: userDoc.escalationStartHour ?? 16,
    hourlyNotificationsEnabled: Boolean(userDoc.hourlyNotificationsEnabled),
    streakCount: userDoc.streakCount ?? 0,
    lastCompletedDate: userDoc.lastCompletedDate || null,
    checkInCycleStartDate: userDoc.checkInCycleStartDate || null,
    lastWeeklyCheckInDate: userDoc.lastWeeklyCheckInDate || null,
    createdAt: userDoc.createdAt ? new Date(userDoc.createdAt).toISOString() : null,
  };
}

/**
 * Loads the complete cloud state scoped strictly to `userId`.
 * @param {import('mongodb').Db} db
 * @param {import('mongodb').ObjectId} userId
 */
async function loadFullUserState(db, userId) {
  const [userDoc, workouts, weeklyCheckIns, exerciseSetDocs] = await Promise.all([
    db.collection('users').findOne({ _id: userId }),
    db.collection('workouts')
      .find({ userId })
      .sort({ timestamp: -1 })
      .limit(200)
      .toArray(),
    db.collection('weekly_checkins')
      .find({ userId })
      .sort({ timestamp: -1 })
      .limit(100)
      .toArray(),
    db.collection('exercise_sets')
      .find({ userId })
      .toArray(),
  ]);

  if (!userDoc) {
    return null;
  }

  const exerciseSetsByCategory = {};
  const exerciseSetDatesByCategory = {};
  const exerciseSetHistoryByCategory = {};
  for (const doc of exerciseSetDocs) {
    if (doc.categoryId && doc.exercises && typeof doc.exercises === 'object') {
      exerciseSetsByCategory[doc.categoryId] = doc.exercises;
      if (doc.updatedAt) {
        exerciseSetDatesByCategory[doc.categoryId] = new Date(doc.updatedAt).toISOString();
      }
      if (doc.history && typeof doc.history === 'object') {
        exerciseSetHistoryByCategory[doc.categoryId] = doc.history;
      }
    }
  }

  return {
    user: sanitizeUser(userDoc),
    streak: {
      streakCount: userDoc.streakCount ?? 0,
      lastCompletedDate: userDoc.lastCompletedDate || null,
      checkInCycleStartDate: userDoc.checkInCycleStartDate || null,
      lastWeeklyCheckInDate: userDoc.lastWeeklyCheckInDate || null,
      escalationStartHour: userDoc.escalationStartHour ?? 16,
      hourlyNotificationsEnabled: Boolean(userDoc.hourlyNotificationsEnabled),
    },
    workouts: workouts.map((w) => ({
      id: w._id.toString(),
      category: w.category,
      date_string: w.dateString,
      timestamp: w.timestamp,
      notes: w.notes || null,
    })),
    weeklyCheckIns: weeklyCheckIns.map((c) => ({
      id: c._id.toString(),
      date_string: c.dateString,
      timestamp: c.timestamp,
      weight_value: c.weightValue,
      weight_unit: c.weightUnit,
      weight_source: c.weightSource,
      body_photo_path: c.bodyPhotoPath,
      scale_photo_path: c.scalePhotoPath || null,
      notes: c.notes || null,
      streak_at_checkin: c.streakAtCheckIn ?? 0,
    })),
    exerciseSetsByCategory,
    exerciseSetDatesByCategory,
    exerciseSetHistoryByCategory,
  };
}

module.exports = {
  sanitizeUser,
  loadFullUserState,
};
