const dns = require('dns');
const { MongoClient } = require('mongodb');

/**
 * Global connection cache so warm Vercel serverless invocations reuse
 * the same MongoClient and Db instance instead of opening new sockets per request.
 */
const globalCache = globalThis.__maxxiMongoCache || {
  client: null,
  db: null,
  promise: null,
  indexesReady: false,
};
globalThis.__maxxiMongoCache = globalCache;

/**
 * On Windows local development networks where Node's c-ares default resolver
 * returns ECONNREFUSED on SRV queries, fall back to public DNS for `mongodb+srv://`.
 * Never alters DNS servers on Linux / Vercel serverless runtimes.
 */
async function ensureWindowsSrvResolution(uri) {
  if (process.platform !== 'win32' || !uri.startsWith('mongodb+srv://')) {
    return;
  }
  try {
    const afterScheme = uri.slice('mongodb+srv://'.length);
    const hostPart = (afterScheme.includes('@') ? afterScheme.split('@')[1] : afterScheme)
      .split('/')[0]
      .split('?')[0];
    if (!hostPart) return;
    await dns.promises.resolveSrv(`_mongodb._tcp.${hostPart}`);
  } catch (err) {
    if (err && (err.code === 'ECONNREFUSED' || err.code === 'ETIMEOUT')) {
      dns.setServers(['8.8.8.8', '1.1.1.1']);
    }
  }
}

/**
 * Connects to MongoDB Atlas using `process.env.MONGODB_URI` with standard TLS
 * and serverless-friendly timeouts, reusing cached connections across invocations.
 * @returns {Promise<import('mongodb').Db>}
 */
async function connectToDatabase() {
  if (globalCache.db) {
    return globalCache.db;
  }
  if (globalCache.promise) {
    return globalCache.promise;
  }

  globalCache.promise = (async () => {
    const uri = (process.env.MONGODB_URI || '').trim();
    const dbName = (process.env.MONGODB_DB_NAME || 'maxxi_app').trim();

    if (!uri) {
      throw new Error('MONGODB_URI is missing in environment configuration.');
    }

    await ensureWindowsSrvResolution(uri);

    const mongoClient = new MongoClient(uri, {
      maxPoolSize: 10,
      minPoolSize: 0,
      serverSelectionTimeoutMS: 5000,
      connectTimeoutMS: 5000,
      socketTimeoutMS: 20000,
    });

    await mongoClient.connect();
    const db = mongoClient.db(dbName);

    if (!globalCache.indexesReady) {
      await ensureIndexes(db);
      globalCache.indexesReady = true;
    }

    globalCache.client = mongoClient;
    globalCache.db = db;
    return db;
  })();

  try {
    return await globalCache.promise;
  } catch (err) {
    globalCache.promise = null;
    if (
      err &&
      typeof err.message === 'string' &&
      (err.message.includes('SSL alert number 80') ||
        err.message.includes('TLSV1_ALERT_INTERNAL_ERROR'))
    ) {
      console.error(
        '[Maxxi Backend] MongoDB Atlas TLS handshake failed (Alert 80). Verify Atlas Network Access IP Allowlist (e.g., 0.0.0.0/0 for Vercel) and cluster status.'
      );
    }
    throw err;
  }
}

/**
 * Creates unique and query performance indexes across Maxxi collections.
 * @param {import('mongodb').Db} db
 */
async function ensureIndexes(db) {
  await Promise.all([
    db.collection('users').createIndex({ email: 1 }, { unique: true }),
    db.collection('workouts').createIndex(
      { userId: 1, dateString: 1 },
      { unique: true }
    ),
    db.collection('workouts').createIndex({ userId: 1, timestamp: -1 }),
    db.collection('weekly_checkins').createIndex({ userId: 1, timestamp: -1 }),
    db.collection('exercise_sets').createIndex(
      { userId: 1, categoryId: 1 },
      { unique: true }
    ),
    db.collection('password_resets').createIndex(
      { expiresAt: 1 },
      { expireAfterSeconds: 0 }
    ),
    db.collection('password_resets').createIndex({ email: 1 }),
  ]);
}

function hasDb() {
  return Boolean(globalCache.db);
}

/**
 * Returns the initialized Db instance (for handlers after startup).
 * @returns {import('mongodb').Db}
 */
function getDb() {
  if (!globalCache.db) {
    throw new Error('Database not initialized. Call connectToDatabase() first.');
  }
  return globalCache.db;
}

/**
 * Allows injecting a mock/in-memory DB instance during unit testing.
 * @param {import('mongodb').Db | null} db
 */
function setDbForTests(db) {
  globalCache.db = db;
  globalCache.promise = null;
  globalCache.indexesReady = Boolean(db);
}

async function closeDatabase() {
  globalCache.promise = null;
  globalCache.indexesReady = false;
  if (globalCache.client) {
    await globalCache.client.close();
    globalCache.client = null;
  }
  globalCache.db = null;
}

module.exports = {
  connectToDatabase,
  ensureIndexes,
  hasDb,
  getDb,
  setDbForTests,
  closeDatabase,
};
