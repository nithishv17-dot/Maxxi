const dns = require('dns');
const { MongoClient } = require('mongodb');

let client = null;
let dbInstance = null;

/**
 * Ensures `mongodb+srv://` DNS SRV resolution works on Windows networks where
 * Node's c-ares default resolver (often router/loopback) returns ECONNREFUSED.
 */
async function ensureSrvResolution(uri) {
  if (!uri.startsWith('mongodb+srv://')) return;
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
 * Connects to MongoDB Atlas using environment config and ensures indexes exist.
 * @returns {Promise<import('mongodb').Db>}
 */
async function connectToDatabase() {
  if (dbInstance) {
    return dbInstance;
  }

  const uri = process.env.MONGODB_URI;
  const dbName = process.env.MONGODB_DB_NAME || 'maxxi_app';

  if (!uri) {
    throw new Error('MONGODB_URI is missing in environment configuration.');
  }

  await ensureSrvResolution(uri);

  client = new MongoClient(uri, {
    maxPoolSize: 10,
    serverSelectionTimeoutMS: 10000,
  });

  await client.connect();
  dbInstance = client.db(dbName);

  await ensureIndexes(dbInstance);
  return dbInstance;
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

/**
 * Returns the initialized Db instance (for handlers after startup).
 * @returns {import('mongodb').Db}
 */
function getDb() {
  if (!dbInstance) {
    throw new Error('Database not initialized. Call connectToDatabase() first.');
  }
  return dbInstance;
}

/**
 * Allows injecting a mock/in-memory DB instance during unit testing.
 * @param {import('mongodb').Db | null} db
 */
function setDbForTests(db) {
  dbInstance = db;
}

async function closeDatabase() {
  if (client) {
    await client.close();
    client = null;
    dbInstance = null;
  }
}

module.exports = {
  connectToDatabase,
  ensureIndexes,
  getDb,
  setDbForTests,
  closeDatabase,
};
