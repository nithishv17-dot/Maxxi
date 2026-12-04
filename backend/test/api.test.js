const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

const test = require('node:test');
const assert = require('node:assert/strict');
const { ObjectId } = require('mongodb');
const { setDbForTests } = require('../src/config/db');
const { createApp } = require('../src/app');

function matchesQuery(doc, query = {}) {
  for (const [key, val] of Object.entries(query)) {
    const docVal = doc[key];
    if (val && typeof val === 'object' && !(val instanceof ObjectId) && !(val instanceof Date)) {
      if ('$gt' in val) {
        if (!(docVal instanceof Date && docVal.getTime() > val.$gt.getTime())) {
          return false;
        }
        continue;
      }
      if ('$in' in val) {
        if (!val.$in.some((item) => String(item) === String(docVal))) {
          return false;
        }
        continue;
      }
    }
    if (docVal instanceof ObjectId || val instanceof ObjectId) {
      if (String(docVal) !== String(val)) return false;
    } else if (docVal !== val) {
      return false;
    }
  }
  return true;
}

function createInMemoryDb() {
  const store = {
    users: [],
    workouts: [],
    weekly_checkins: [],
    exercise_sets: [],
    password_resets: [],
  };

  function makeCollection(name) {
    const rows = store[name];
    return {
      async createIndex() {},
      async findOne(query) {
        return rows.find((d) => matchesQuery(d, query)) || null;
      },
      find(query = {}) {
        let filtered = rows.filter((d) => matchesQuery(d, query));
        const cursor = {
          sort(sortSpec) {
            const [[field, dir]] = Object.entries(sortSpec);
            filtered = [...filtered].sort((a, b) => {
              const av = String(a[field] || '');
              const bv = String(b[field] || '');
              return dir < 0 ? bv.localeCompare(av) : av.localeCompare(bv);
            });
            return cursor;
          },
          limit(n) {
            filtered = filtered.slice(0, n);
            return cursor;
          },
          async toArray() {
            return filtered;
          },
        };
        return cursor;
      },
      async insertOne(doc) {
        if (name === 'users' && rows.some((u) => u.email === doc.email)) {
          const err = new Error('E11000 duplicate key');
          err.code = 11000;
          throw err;
        }
        if (
          name === 'workouts' &&
          rows.some(
            (w) =>
              String(w.userId) === String(doc.userId) && w.dateString === doc.dateString
          )
        ) {
          const err = new Error('E11000 duplicate key');
          err.code = 11000;
          throw err;
        }
        const insertedId = new ObjectId();
        const copy = { _id: insertedId, ...doc };
        rows.push(copy);
        return { insertedId };
      },
      async updateOne(query, update, options = {}) {
        const idx = rows.findIndex((d) => matchesQuery(d, query));
        if (idx >= 0) {
          rows[idx] = { ...rows[idx], ...(update.$set || {}) };
          return { matchedCount: 1, modifiedCount: 1 };
        }
        if (options.upsert) {
          const copy = { _id: new ObjectId(), ...query, ...(update.$set || {}) };
          rows.push(copy);
          return { matchedCount: 0, upsertedCount: 1 };
        }
        return { matchedCount: 0, modifiedCount: 0 };
      },
      async findOneAndUpdate(query, update) {
        const idx = rows.findIndex((d) => matchesQuery(d, query));
        if (idx < 0) return null;
        rows[idx] = { ...rows[idx], ...(update.$set || {}) };
        return rows[idx];
      },
      async deleteMany(query) {
        const before = rows.length;
        store[name] = rows.filter((d) => !matchesQuery(d, query));
        return { deletedCount: before - store[name].length };
      },
    };
  }

  return {
    databaseName: 'maxxi_app_test',
    _store: store,
    collection: makeCollection,
  };
}

let mockDb;
let server;
let baseUrl;

test.before(async () => {
  process.env.JWT_SECRET = process.env.JWT_SECRET || 'maxxi_test_jwt_secret';
  mockDb = createInMemoryDb();
  setDbForTests(mockDb);

  const app = createApp();
  await new Promise((resolve) => {
    server = app.listen(0, '127.0.0.1', () => {
      const addr = server.address();
      baseUrl = `http://127.0.0.1:${addr.port}`;
      resolve();
    });
  });
});

test.after(async () => {
  setDbForTests(null);
  if (server) {
    await new Promise((resolve) => server.close(resolve));
  }
});

test('Auth validation, bcrypt hashing, JWT session, single daily completion, and multi-user isolation', async () => {
  const emailA = 'alex@maxxi.fit';
  const emailB = 'sam@maxxi.fit';

  // 1. Short password rejected
  const shortPwRes = await fetch(`${baseUrl}/api/auth/signup`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      name: 'Alex Rivera',
      email: emailA,
      password: 'short',
    }),
  });
  assert.equal(shortPwRes.status, 400);
  const shortPwJson = await shortPwRes.json();
  assert.match(shortPwJson.error, /8 characters/i);

  // 2. Sign up User A
  const signUpRes = await fetch(`${baseUrl}/api/auth/signup`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      name: 'Alex Rivera',
      email: emailA,
      password: 'Password123!',
    }),
  });
  assert.equal(signUpRes.status, 201);
  const signUpJson = await signUpRes.json();
  assert.ok(signUpJson.token);
  assert.equal(signUpJson.user.name, 'Alex Rivera');
  assert.equal(signUpJson.user.email, emailA);
  assert.equal(signUpJson.user.passwordHash, undefined);

  // Verify stored password hash uses bcrypt and never plaintext
  const storedUserA = mockDb._store.users.find((u) => u.email === emailA);
  assert.ok(storedUserA.passwordHash.startsWith('$2'));
  assert.notEqual(storedUserA.passwordHash, 'Password123!');

  // 3. Duplicate email rejected
  const dupSignUp = await fetch(`${baseUrl}/api/auth/signup`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      name: 'Alex 2',
      email: emailA,
      password: 'Password123!',
    }),
  });
  assert.equal(dupSignUp.status, 409);

  // 4. Wrong password rejected on login
  const badLoginRes = await fetch(`${baseUrl}/api/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: emailA, password: 'WrongPassword!' }),
  });
  assert.equal(badLoginRes.status, 401);

  // 5. Valid login succeeds
  const loginRes = await fetch(`${baseUrl}/api/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: emailA, password: 'Password123!' }),
  });
  assert.equal(loginRes.status, 200);
  const loginJson = await loginRes.json();
  const headersA = {
    'Content-Type': 'application/json',
    Authorization: `Bearer ${loginJson.token}`,
  };

  // 6. Log workout for today (1st -> 201) & reject duplicate day completion (2nd -> 200 alreadyCompleted)
  const today = '2026-12-03';
  const w1 = await fetch(`${baseUrl}/api/workouts`, {
    method: 'POST',
    headers: headersA,
    body: JSON.stringify({
      category: 'chest_triceps',
      dateString: today,
      timestamp: '2026-12-03T18:00:00.000Z',
      notes: 'Flat press: 60/65/70 kg',
      streakCount: 1,
    }),
  });
  assert.equal(w1.status, 201);
  assert.equal((await w1.json()).alreadyCompleted, false);

  const w2 = await fetch(`${baseUrl}/api/workouts`, {
    method: 'POST',
    headers: headersA,
    body: JSON.stringify({
      category: 'back_biceps',
      dateString: today,
      timestamp: '2026-12-03T19:00:00.000Z',
      streakCount: 2,
    }),
  });
  assert.equal(w2.status, 200);
  const w2Json = await w2.json();
  assert.equal(w2Json.alreadyCompleted, true);
  assert.equal(w2Json.state.workouts.length, 1);

  // 7. Upsert exercise sets, weekly check-in, and preferences for User A
  const setsRes = await fetch(`${baseUrl}/api/exercise-sets/chest_triceps`, {
    method: 'PUT',
    headers: headersA,
    body: JSON.stringify({
      exercises: { 'flat-press': ['60', '65', '70'] },
    }),
  });
  assert.equal(setsRes.status, 200);

  const checkInRes = await fetch(`${baseUrl}/api/checkins`, {
    method: 'POST',
    headers: headersA,
    body: JSON.stringify({
      dateString: today,
      timestamp: '2026-12-03T19:15:00.000Z',
      weightValue: 74.5,
      weightUnit: 'kg',
      weightSource: 'manual',
      bodyPhotoPath: '/local/body_photo.jpg',
      streakAtCheckIn: 1,
    }),
  });
  assert.equal(checkInRes.status, 201);

  const prefsRes = await fetch(`${baseUrl}/api/preferences`, {
    method: 'PUT',
    headers: headersA,
    body: JSON.stringify({
      escalationStartHour: 17,
      hourlyNotificationsEnabled: true,
    }),
  });
  assert.equal(prefsRes.status, 200);
  assert.equal((await prefsRes.json()).user.escalationStartHour, 17);

  // 8. Sign up User B & verify zero data leakage from User A
  const signUpB = await fetch(`${baseUrl}/api/auth/signup`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      name: 'Sam Lee',
      email: emailB,
      password: 'Password456!',
    }),
  });
  assert.equal(signUpB.status, 201);
  const jsonB = await signUpB.json();
  assert.equal(jsonB.state.workouts.length, 0);
  assert.equal(jsonB.state.weeklyCheckIns.length, 0);
  assert.deepEqual(jsonB.state.exerciseSetsByCategory, {});
  assert.equal(jsonB.state.streak.streakCount, 0);

  // 9. Reject unauthenticated state request
  const unauth = await fetch(`${baseUrl}/api/state`);
  assert.equal(unauth.status, 401);
});

test('Vercel entrypoint app.js exports Express app without starting a server loop', async () => {
  const vercelApp = require('../app');
  const srcApp = require('../src/app');
  assert.equal(typeof vercelApp, 'function');
  assert.equal(typeof vercelApp.use, 'function');
  assert.equal(typeof srcApp, 'function');
  assert.equal(typeof srcApp.createApp, 'function');

  const tempServer = vercelApp.listen(0, '127.0.0.1');
  await new Promise((resolve) => tempServer.once('listening', resolve));
  const { port } = tempServer.address();
  const healthRes = await fetch(`http://127.0.0.1:${port}/health`);
  assert.equal(healthRes.status, 200);
  const body = await healthRes.json();
  assert.equal(body.ok, true);
  await new Promise((resolve) => tempServer.close(resolve));
});

test('Error handler sanitizes raw OpenSSL/MongoDB driver errors from client response', async () => {
  setDbForTests({
    collection() {
      const err = new Error(
        '80AE92B5B07F0000:error:0A000438:SSL routines:ssl3_read_bytes:tlsv1 alert internal error on ac-u3zl1bw-shard-00-01.4eztfsr.mongodb.net:27017'
      );
      err.name = 'MongoServerSelectionError';
      throw err;
    },
  });

  const testApp = createApp();
  const tempServer = testApp.listen(0, '127.0.0.1');
  await new Promise((resolve) => tempServer.once('listening', resolve));
  const { port } = tempServer.address();

  const res = await fetch(`http://127.0.0.1:${port}/api/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: 'alex@maxxi.fit', password: 'Password123!' }),
  });
  assert.equal(res.status, 503);
  const json = await res.json();
  assert.equal(
    json.error,
    'Cloud database is temporarily unavailable. Please try again shortly.'
  );
  assert.doesNotMatch(json.error, /SSL routines|tlsv1|ac-u3zl1bw|mongodb\.net/i);

  await new Promise((resolve) => tempServer.close(resolve));
  setDbForTests(mockDb);
});

test('POST /api/auth/google validates, verifies audience via OAuth2Client, and issues JWT', async () => {
  const { setGoogleVerifierForTests } = require('../src/routes/auth');
  const prevClientId = process.env.GOOGLE_CLIENT_ID;
  process.env.GOOGLE_CLIENT_ID =
    '57219954065-ntq2tpaj57jgqcqivedd09cjfaqnl6e1.apps.googleusercontent.com';

  try {
    // 1. Missing idToken -> 400
    const missingRes = await fetch(`${baseUrl}/api/auth/google`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({}),
    });
    assert.equal(missingRes.status, 400);
    assert.match((await missingRes.json()).error, /required/i);

    // 2. Malformed idToken rejected by official OAuth2Client.verifyIdToken -> 401
    setGoogleVerifierForTests(null);
    const malformedRes = await fetch(`${baseUrl}/api/auth/google`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ idToken: 'not-a-valid-jwt' }),
    });
    assert.equal(malformedRes.status, 401);
    assert.match((await malformedRes.json()).error, /invalid or expired/i);

    // 3. Audience mismatch rejected -> 401
    setGoogleVerifierForTests(async (_token, audience) => {
      assert.equal(audience, process.env.GOOGLE_CLIENT_ID);
      throw new Error('Wrong recipient, payload audience != requiredAudience');
    });
    const badAudRes = await fetch(`${baseUrl}/api/auth/google`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ idToken: 'header.payload.sig' }),
    });
    assert.equal(badAudRes.status, 401);
    assert.match((await badAudRes.json()).error, /audience mismatch/i);

    // 4. Valid verified Google token issues JWT & creates google user
    setGoogleVerifierForTests(async (token, audience) => {
      assert.equal(token, 'valid.google.id.token');
      assert.equal(audience, process.env.GOOGLE_CLIENT_ID);
      return {
        sub: 'google-sub-999',
        email: 'google.athlete@maxxi.fit',
        email_verified: true,
        name: 'Jordan Maxxi',
      };
    });

    const validRes = await fetch(`${baseUrl}/api/auth/google`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ idToken: 'valid.google.id.token' }),
    });
    assert.equal(validRes.status, 200);
    const validJson = await validRes.json();
    assert.ok(validJson.token);
    assert.equal(validJson.user.email, 'google.athlete@maxxi.fit');
    assert.equal(validJson.user.name, 'Jordan Maxxi');
    assert.equal(validJson.user.authProvider, 'google');

    // Issued JWT authenticates subsequent state request & starts empty
    const stateRes = await fetch(`${baseUrl}/api/state`, {
      headers: { Authorization: `Bearer ${validJson.token}` },
    });
    assert.equal(stateRes.status, 200);
    const googleState = await stateRes.json();
    assert.equal(googleState.workouts.length, 0);
    assert.equal(googleState.weeklyCheckIns.length, 0);
    assert.deepEqual(googleState.exerciseSetsByCategory, {});
    assert.equal(googleState.streak.streakCount, 0);
  } finally {
    setGoogleVerifierForTests(null);
    process.env.GOOGLE_CLIENT_ID = prevClientId;
  }
});

test('POST /api/auth/register creates clean empty state and ignores forged userId parameters', async () => {
  const regRes = await fetch(`${baseUrl}/api/auth/register`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      name: 'Taylor Clean',
      email: 'taylor@maxxi.fit',
      password: 'Password789!',
    }),
  });
  assert.equal(regRes.status, 201);
  const regJson = await regRes.json();
  assert.equal(regJson.state.workouts.length, 0);
  assert.equal(regJson.state.weeklyCheckIns.length, 0);
  assert.deepEqual(regJson.state.exerciseSetsByCategory, {});
  assert.equal(regJson.state.streak.streakCount, 0);
  assert.equal(regJson.state.streak.lastCompletedDate, null);

  const victimUser = mockDb._store.users.find((u) => u.email === 'alex@maxxi.fit');
  const forgedHeaders = {
    'Content-Type': 'application/json',
    Authorization: `Bearer ${regJson.token}`,
  };

  // Attempt to forge another userId in query & body
  const getForged = await fetch(
    `${baseUrl}/api/state?userId=${victimUser._id.toString()}`,
    { headers: forgedHeaders }
  );
  assert.equal(getForged.status, 200);
  const forgedState = await getForged.json();
  assert.equal(forgedState.user.email, 'taylor@maxxi.fit');
  assert.equal(forgedState.workouts.length, 0);

  const writeForged = await fetch(`${baseUrl}/api/workouts`, {
    method: 'POST',
    headers: forgedHeaders,
    body: JSON.stringify({
      userId: victimUser._id.toString(),
      category: 'legs_forearms',
      dateString: '2026-12-04',
      streakCount: 99,
    }),
  });
  assert.equal(writeForged.status, 201);
  const taylorWorkouts = mockDb._store.workouts.filter(
    (w) => String(w.userId) === String(regJson.user.id)
  );
  const alexWorkoutsOnDec4 = mockDb._store.workouts.filter(
    (w) => String(w.userId) === String(victimUser._id) && w.dateString === '2026-12-04'
  );
  assert.equal(taylorWorkouts.length, 1);
  assert.equal(alexWorkoutsOnDec4.length, 0);
});
