const os = require('os');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '.env') });

const { connectToDatabase, closeDatabase } = require('./src/config/db');
const { createApp } = require('./src/app');

const PORT = Number(process.env.PORT) || 4000;

function getLanAddresses() {
  const nets = os.networkInterfaces();
  const ips = [];
  for (const name of Object.keys(nets)) {
    for (const net of nets[name] || []) {
      if (net.family === 'IPv4' && !net.internal) {
        ips.push(net.address);
      }
    }
  }
  return ips;
}

async function start() {
  try {
    const db = await connectToDatabase();
    console.log(`[Maxxi Backend] Connected to MongoDB Atlas database: ${db.databaseName}`);

    const app = createApp();
    const server = app.listen(PORT, '0.0.0.0', () => {
      console.log(`[Maxxi Backend] Listening on http://localhost:${PORT}`);
      console.log(`[Maxxi Backend] Android Emulator URL: http://10.0.2.2:${PORT}`);
      for (const ip of getLanAddresses()) {
        console.log(`[Maxxi Backend] LAN Device URL: http://${ip}:${PORT}`);
      }
    });

    const shutdown = async () => {
      server.close(async () => {
        await closeDatabase();
        process.exit(0);
      });
    };

    process.on('SIGINT', shutdown);
    process.on('SIGTERM', shutdown);
  } catch (err) {
    console.error('[Maxxi Backend] Failed to start server:', err);
    process.exit(1);
  }
}

start();
