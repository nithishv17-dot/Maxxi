const express = require('express');
const cors = require('cors');
const { connectToDatabase, hasDb } = require('./config/db');
const authRoutes = require('./routes/auth');
const syncRoutes = require('./routes/sync');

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

  // Ensure lazy MongoDB Atlas connection for serverless (Vercel) invocations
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

  // Centralized error handler
  app.use((err, _req, res, _next) => {
    console.error('[Maxxi Backend Error]', err);
    res.status(err.status || 500).json({
      error: err.message || 'Internal server error.',
    });
  });

  return app;
}

module.exports = { createApp };
