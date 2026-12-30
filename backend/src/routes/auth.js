const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const rateLimit = require('express-rate-limit');
const pool = require('../db');

const router = express.Router();
const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 10,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  message: { message: 'Too many attempts. Please try again later.' },
});

function normalizeMobile(value) {
  return typeof value === 'string' ? value.trim().replace(/[\s()-]/g, '') : '';
}

function issueToken(user) {
  return jwt.sign(
    { name: user.name },
    process.env.JWT_SECRET,
    { subject: String(user.id), expiresIn: '12h' },
  );
}

router.post('/register', authLimiter, async (req, res, next) => {
  const name = typeof req.body.name === 'string' ? req.body.name.trim() : '';
  const mobile = normalizeMobile(req.body.mobile);
  const password = req.body.password;
  if (!name || name.length > 120 || !/^\+?\d{10,15}$/.test(mobile)) {
    return res.status(400).json({ message: 'Enter a name and a valid mobile number.' });
  }
  if (typeof password !== 'string' || password.length < 8 || password.length > 128) {
    return res.status(400).json({ message: 'Password must be 8–128 characters.' });
  }

  try {
    const passwordHash = await bcrypt.hash(password, 12);
    const [result] = await pool.execute(
      'INSERT INTO users (name, mobile, password_hash) VALUES (?, ?, ?)',
      [name, mobile, passwordHash],
    );
    const user = { id: result.insertId, name, mobile };
    return res.status(201).json({ token: issueToken(user), user });
  } catch (error) {
    if (error.code === 'ER_DUP_ENTRY') {
      return res.status(409).json({ message: 'An account already uses this mobile number.' });
    }
    return next(error);
  }
});

router.post('/login', authLimiter, async (req, res, next) => {
  const mobile = normalizeMobile(req.body.mobile);
  const password = req.body.password;
  if (!/^\+?\d{10,15}$/.test(mobile) || typeof password !== 'string') {
    return res.status(400).json({ message: 'Enter a valid mobile number and password.' });
  }

  try {
    const [rows] = await pool.execute(
      'SELECT id, name, mobile, password_hash FROM users WHERE mobile = ? LIMIT 1',
      [mobile],
    );
    const user = rows[0];
    if (!user || !(await bcrypt.compare(password, user.password_hash))) {
      return res.status(401).json({ message: 'Incorrect mobile number or password.' });
    }
    return res.json({
      token: issueToken(user),
      user: { id: user.id, name: user.name, mobile: user.mobile },
    });
  } catch (error) {
    return next(error);
  }
});

router.post('/forgot-password', (_req, res) => {
  return res.status(503).json({
    message: 'Password reset delivery is not configured. Contact your BuildPro administrator.',
  });
});

module.exports = router;
