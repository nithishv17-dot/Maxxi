const express = require('express');
const cors = require('cors');
const { connectToDatabase, hasDb } = require('./config/db');
const authRoutes = require('./routes/auth');
const syncRoutes = require('./routes/sync');

/**
 * Detects low-level MongoDB driver / OpenSSL / connection errors so raw
 * internal diagnostics stay in server logs and never leak to mobile clients.
 */
function isDatabaseOrTlsError(err) {
  if (!err) return false;
  const name = String(err.name || '');
  const msg = String(err.message || '');
  return (
    name.startsWith('Mongo') ||
    msg.includes('SSL routines') ||
    msg.includes('TLSV1_ALERT') ||
    msg.includes('tlsv1 alert') ||
    msg.includes('Database not initialized') ||
    msg.includes('MONGODB_URI') ||
    msg.includes('ECONNREFUSED') ||
    msg.includes('Server selection timed out')
  );
}

function createApp() {
  const app = express();

  const corsOrigin = process.env.CORS_ORIGIN || '*';
  app.use(
    cors({
      origin: corsOrigin === '*' ? true : corsOrigin.split(',').map((s) => s.trim()),
      credentials: false,
    })
  );
  app.use(express.json({ limit: '2mb' }));

  app.get('/', (_req, res) => {
    res.json({
      service: 'Maxxi Cloud API',
      status: 'ok',
    });
  });

  app.get('/health', (_req, res) => {
    res.json({ ok: true, service: 'maxxi-backend' });
  });

  // Lazily establish and reuse cached MongoDB Atlas connection for /api routes
  app.use('/api', async (_req, _res, next) => {
    try {
      if (!hasDb()) {
        await connectToDatabase();
      }
      next();
    } catch (err) {
      next(err);
    }
  });

  app.use('/api/auth', authRoutes);
  app.use('/api', syncRoutes);

  // Centralized error handler: log raw details server-side, send clean JSON to client
  app.use((err, _req, res, _next) => {
    console.error('[Maxxi Backend Error]', err);

    if (typeof err?.status === 'number' && err.status >= 400 && err.status < 500) {
      return res.status(err.status).json({
        error: err.message || 'Invalid request.',
      });
    }

    if (isDatabaseOrTlsError(err)) {
      return res.status(503).json({
        error: 'Cloud database is temporarily unavailable. Please try again shortly.',
      });
    }

    return res.status(500).json({
      error: 'An unexpected server error occurred. Please try again.',
    });
  });

  return app;
}

const app = createApp();
app.createApp = createApp;

// Only start an HTTP server loop when executed directly in local development
if (require.main === module && !process.env.VERCEL) {
  const path = require('path');
  require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

  const port = Number(process.env.PORT) || 4000;
  connectToDatabase()
    .then(() => {
      app.listen(port, '0.0.0.0', () => {
        console.log(`[Maxxi Backend] Listening on http://localhost:${port}`);
      });
    })
    .catch((err) => {
      console.error('[Maxxi Backend] Startup failed:', err);
      process.exit(1);
    });
}

module.exports = app;
