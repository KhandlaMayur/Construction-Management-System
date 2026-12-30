const express = require('express');
const pool = require('../db');
const requireAuth = require('../middleware/auth');

const router = express.Router();
const allowedModules = new Set([
  'attendance',
  'expenditure',
  'rent',
  'inventory',
  'purchase',
  'analysis',
  'suggestions',
  'map',
  'vendor-details',
  'association',
  'sites-projects',
  'labour-payments',
  'estimates-billing',
  'daily-site-report',
  'rental-returns',
]);

function recordTitle(payload) {
  const preferred = /title|name|material|worker|equipment|client|project|rental item|site/i;
  const entry = Object.entries(payload).find(
    ([key, value]) => preferred.test(key) && typeof value === 'string' && value.trim(),
  );
  return (entry ? entry[1] : 'New record').trim().slice(0, 180);
}

function recordAmount(payload) {
  for (const [key, value] of Object.entries(payload)) {
    if (/amount|cost|price|rate|charge|budget|total/i.test(key) && value !== '') {
      const number = Number(String(value).replace(/[^\d.-]/g, ''));
      if (Number.isFinite(number) && number >= 0) return number;
    }
  }
  return null;
}

function recordStatus(payload) {
  const item = Object.entries(payload).find(([key]) => /status$/i.test(key));
  return item ? String(item[1]).slice(0, 40).toLowerCase() : null;
}

function recordDate(payload) {
  const item = Object.entries(payload).find(([key]) => /^date$/i.test(key));
  const value = item && String(item[1]);
  return value && /^\d{4}-\d{2}-\d{2}$/.test(value) ? value : null;
}

function parsePayload(value) {
  if (typeof value === 'string') return JSON.parse(value);
  return value;
}

function isValidPayload(body) {
  return (
    body &&
    typeof body === 'object' &&
    !Array.isArray(body) &&
    Object.keys(body).length > 0
  );
}

router.use(requireAuth);

router.get('/:slug', async (req, res, next) => {
  const { slug } = req.params;
  if (!allowedModules.has(slug)) {
    return res.status(404).json({ message: 'This BuildPro module does not exist.' });
  }
  try {
    const [rows] = await pool.execute(
      `SELECT id, title, amount, status, record_date, payload, created_at
       FROM module_records
       WHERE user_id = ? AND module_slug = ?
       ORDER BY created_at DESC
       LIMIT 100`,
      [req.user.id, slug],
    );
    const records = rows.map((row) => ({
      id: row.id,
      title: row.title,
      amount: row.amount === null ? null : Number(row.amount),
      status: row.status,
      date: row.record_date,
      createdAt: row.created_at,
      ...parsePayload(row.payload),
    }));
    return res.json({ data: { records } });
  } catch (error) {
    return next(error);
  }
});

router.post('/:slug', async (req, res, next) => {
  const { slug } = req.params;
  if (!allowedModules.has(slug)) {
    return res.status(404).json({ message: 'This BuildPro module does not exist.' });
  }
  if (!isValidPayload(req.body)) {
    return res.status(400).json({ message: 'Provide fields for the new record.' });
  }

  try {
    const payload = req.body;
    const title = recordTitle(payload);
    const [result] = await pool.execute(
      `INSERT INTO module_records
         (user_id, module_slug, title, amount, status, record_date, payload)
       VALUES (?, ?, ?, ?, ?, COALESCE(?, CURRENT_DATE), ?)`,
      [
        req.user.id,
        slug,
        title,
        recordAmount(payload),
        recordStatus(payload),
        recordDate(payload),
        JSON.stringify(payload),
      ],
    );
    return res.status(201).json({
      data: {
        id: result.insertId,
        module: slug,
        title,
        message: 'Record saved.',
      },
    });
  } catch (error) {
    return next(error);
  }
});

router.put('/:slug/:id', async (req, res, next) => {
  const { slug, id } = req.params;
  if (!allowedModules.has(slug)) {
    return res.status(404).json({ message: 'This BuildPro module does not exist.' });
  }
  if (!/^\d+$/.test(id)) {
    return res.status(400).json({ message: 'Invalid record identifier.' });
  }
  if (!isValidPayload(req.body)) {
    return res.status(400).json({ message: 'Provide fields to update this record.' });
  }

  try {
    const payload = req.body;
    const title = recordTitle(payload);
    const [result] = await pool.execute(
      `UPDATE module_records
       SET title = ?,
           amount = ?,
           status = ?,
           record_date = COALESCE(?, record_date),
           payload = ?
       WHERE id = ? AND user_id = ? AND module_slug = ?`,
      [
        title,
        recordAmount(payload),
        recordStatus(payload),
        recordDate(payload),
        JSON.stringify(payload),
        id,
        req.user.id,
        slug,
      ],
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ message: 'Record not found.' });
    }
    return res.json({ data: { id: Number(id), module: slug, title, message: 'Record updated.' } });
  } catch (error) {
    return next(error);
  }
});

router.delete('/:slug/:id', async (req, res, next) => {
  const { slug, id } = req.params;
  if (!allowedModules.has(slug)) {
    return res.status(404).json({ message: 'This BuildPro module does not exist.' });
  }
  if (!/^\d+$/.test(id)) {
    return res.status(400).json({ message: 'Invalid record identifier.' });
  }

  try {
    const [result] = await pool.execute(
      'DELETE FROM module_records WHERE id = ? AND user_id = ? AND module_slug = ?',
      [id, req.user.id, slug],
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ message: 'Record not found.' });
    }
    return res.json({ data: { id: Number(id), message: 'Record deleted.' } });
  } catch (error) {
    return next(error);
  }
});

module.exports = { router, allowedModules };
