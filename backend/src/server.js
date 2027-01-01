require('dotenv').config();

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const pool = require('./db');
const authRoutes = require('./routes/auth');
const dashboardRoutes = require('./routes/dashboard');
const analyticsRoutes = require('./routes/analytics');
const rentalsRoutes = require('./routes/rentals');
const { router: moduleRoutes } = require('./routes/modules');

if (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32) {
  throw new Error('JWT_SECRET must be set to a random secret of at least 32 characters.');
}

const app = express();
app.disable('x-powered-by');
app.use(helmet());

const origins = (process.env.CORS_ORIGINS || '')
  .split(',')
  .map((origin) => origin.trim())
  .filter(Boolean);
const isDev = (process.env.NODE_ENV || 'development') !== 'production';
app.use(
  cors({
    origin: origins.length
      ? origins
      : isDev
        ? /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/
        : false,
  }),
);
app.use(express.json({ limit: '32kb' }));

app.get('/api/health', async (_req, res, next) => {
  try {
    await pool.query('SELECT 1');
    return res.json({ status: 'ok' });
  } catch (error) {
    return next(error);
  }
});
app.use('/api/auth', authRoutes);
app.use('/api/dashboard', dashboardRoutes);
app.use('/api/analytics', analyticsRoutes);
app.use('/api/rentals', rentalsRoutes);
app.use('/api/modules', moduleRoutes);

app.use((_req, res) => res.status(404).json({ message: 'Route not found.' }));
app.use((error, _req, res, _next) => {
  console.error('Request failed:', error.message);
  return res.status(500).json({ message: 'The server could not complete this request.' });
});

const port = Number(process.env.PORT || 3000);
let server;

async function start() {
  await pool.initDatabase();
  console.log('Database tables ready.');
  server = app.listen(port, () => {
    console.log(`BuildPro API listening on port ${port}`);
  });
}

start().catch((error) => {
  console.error('Failed to start BuildPro API:', error.message);
  process.exit(1);
});

async function shutdown() {
  if (!server) {
    await pool.end();
    process.exit(0);
    return;
  }
  server.close(async () => {
    await pool.end();
    process.exit(0);
  });
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
