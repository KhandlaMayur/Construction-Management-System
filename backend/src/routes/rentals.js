const express = require('express');
const pool = require('../db');
const requireAuth = require('../middleware/auth');

const router = express.Router();
router.use(requireAuth);

const DEFAULT_EQUIPMENT = [
  'Centering Plates',
  'Teka (Props)',
  'Aadi (Beams)',
  'Lafara (Channels)',
  'Scaffolding Frames',
  'Concrete Mixer',
  'Vibrator Machine',
  'Other',
];

function pad2(n) {
  return String(n).padStart(2, '0');
}

function localToday() {
  const now = new Date();
  return `${now.getFullYear()}-${pad2(now.getMonth() + 1)}-${pad2(now.getDate())}`;
}

function formatDate(value) {
  if (!value) return null;
  if (typeof value === 'string') {
    const match = value.match(/^(\d{4}-\d{2}-\d{2})/);
    return match ? match[1] : null;
  }
  if (value instanceof Date && !Number.isNaN(value.getTime())) {
    return `${value.getFullYear()}-${pad2(value.getMonth() + 1)}-${pad2(value.getDate())}`;
  }
  return null;
}

function isValidDateStr(value) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const [y, m, d] = value.split('-').map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d));
  return (
    dt.getUTCFullYear() === y &&
    dt.getUTCMonth() === m - 1 &&
    dt.getUTCDate() === d
  );
}

function utcMs(dateStr) {
  const [y, m, d] = dateStr.split('-').map(Number);
  return Date.UTC(y, m - 1, d);
}

function calculateDays(startDate, endDate, { allowFutureZero = false } = {}) {
  if (!isValidDateStr(startDate) || !isValidDateStr(endDate)) return null;
  const diff = Math.round((utcMs(endDate) - utcMs(startDate)) / 86400000);
  if (diff < 0) return allowFutureZero ? 0 : null;
  return Math.max(1, diff);
}

function roundMoney(value) {
  return Math.round((Number(value) + Number.EPSILON) * 100) / 100;
}

function makeReceiptNo(id) {
  return `BP-RENT-${String(id).padStart(5, '0')}`;
}

function equipmentSortRank(name) {
  const idx = DEFAULT_EQUIPMENT.findIndex(
    (item) => item.toLowerCase() === String(name).toLowerCase(),
  );
  return idx === -1 ? DEFAULT_EQUIPMENT.length : idx;
}

function compareEquipment(a, b) {
  const rankDiff = equipmentSortRank(a) - equipmentSortRank(b);
  if (rankDiff !== 0) return rankDiff;
  return String(a).localeCompare(String(b));
}

async function ensureDefaultRates(userId) {
  const [existing] = await pool.execute(
    'SELECT COUNT(*) AS count FROM equipment_rates WHERE user_id = ?',
    [userId],
  );
  if (Number(existing[0]?.count || 0) === 0) {
    for (const name of DEFAULT_EQUIPMENT) {
      await pool.execute(
        `INSERT IGNORE INTO equipment_rates (user_id, equipment_name, daily_rate)
         VALUES (?, ?, 0.00)`,
        [userId, name],
      );
    }
  }
}

async function fetchRates(userId) {
  await ensureDefaultRates(userId);
  const [rows] = await pool.execute(
    `SELECT id, equipment_name, daily_rate, updated_at
     FROM equipment_rates
     WHERE user_id = ?`,
    [userId],
  );
  return rows
    .map((row) => ({
      id: Number(row.id),
      equipmentName: row.equipment_name,
      dailyRate: roundMoney(row.daily_rate),
      updatedAt: row.updated_at,
    }))
    .sort((a, b) => compareEquipment(a.equipmentName, b.equipmentName));
}

function mapRentalRow(row, todayStr) {
  const startDate = formatDate(row.start_date) || todayStr;
  const returnDate = formatDate(row.return_date);
  const status = String(row.status || 'active').toLowerCase() === 'returned'
    ? 'returned'
    : 'active';
  const quantity = Math.max(1, Number(row.quantity || 1));
  const dailyRate = roundMoney(row.daily_rate || 0);

  let totalDays;
  let totalRent;
  if (status === 'returned' && returnDate) {
    const computed = calculateDays(startDate, returnDate);
    totalDays = computed ?? Math.max(1, Number(row.total_days || 1));
    totalRent = roundMoney(quantity * dailyRate * totalDays);
  } else {
    totalDays = calculateDays(startDate, todayStr, { allowFutureZero: true }) ?? 0;
    totalRent = roundMoney(quantity * dailyRate * totalDays);
  }

  return {
    id: Number(row.id),
    equipmentName: row.equipment_name,
    quantity,
    supplier: row.supplier || '',
    site: row.site || '',
    dailyRate,
    startDate,
    returnDate,
    asOfDate: status === 'returned' ? returnDate : todayStr,
    totalDays,
    totalRent,
    status,
    receiptNo: row.receipt_no || (status === 'returned' ? makeReceiptNo(row.id) : null),
    notes: row.notes || '',
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function buildReceipt(rental) {
  return {
    receiptNo: rental.receiptNo || makeReceiptNo(rental.id),
    issuedDate: rental.returnDate || localToday(),
    equipmentName: rental.equipmentName,
    quantity: rental.quantity,
    supplier: rental.supplier,
    site: rental.site,
    dailyRate: rental.dailyRate,
    startDate: rental.startDate,
    returnDate: rental.returnDate,
    totalDays: rental.totalDays,
    totalRent: rental.totalRent,
    notes: rental.notes,
    items: [
      {
        equipmentName: rental.equipmentName,
        quantity: rental.quantity,
        dailyRate: rental.dailyRate,
        startDate: rental.startDate,
        returnDate: rental.returnDate,
        totalDays: rental.totalDays,
        totalRent: rental.totalRent,
      },
    ],
  };
}

function buildMultiReceipt(records) {
  if (records.length === 1) return buildReceipt(records[0]);
  const first = records[0];
  const totalRent = roundMoney(
    records.reduce((sum, r) => sum + Number(r.totalRent || 0), 0),
  );
  const totalQuantity = records.reduce(
    (sum, r) => sum + Number(r.quantity || 0),
    0,
  );
  const startDates = records.map((r) => r.startDate).filter(Boolean).sort();
  return {
    receiptNo: first.receiptNo || makeReceiptNo(first.id),
    issuedDate: first.returnDate || localToday(),
    equipmentName: `${records.length} Equipment Items`,
    quantity: totalQuantity,
    supplier: first.supplier,
    site: first.site,
    dailyRate: 0,
    startDate: startDates[0] || first.startDate,
    returnDate: first.returnDate,
    totalDays: Math.max(...records.map((r) => Number(r.totalDays || 1))),
    totalRent,
    notes: first.notes,
    items: records.map((r) => ({
      equipmentName: r.equipmentName,
      quantity: r.quantity,
      dailyRate: r.dailyRate,
      startDate: r.startDate,
      returnDate: r.returnDate,
      totalDays: r.totalDays,
      totalRent: r.totalRent,
    })),
  };
}

async function lookupSavedRate(userId, equipmentName, fallback = 0) {
  const [rows] = await pool.execute(
    `SELECT daily_rate FROM equipment_rates
     WHERE user_id = ? AND LOWER(equipment_name) = LOWER(?)
     LIMIT 1`,
    [userId, equipmentName],
  );
  if (rows.length > 0) return roundMoney(rows[0].daily_rate);
  return roundMoney(fallback);
}

router.get('/rates', async (req, res, next) => {
  try {
    const rates = await fetchRates(req.user.id);
    return res.json({ data: { rates } });
  } catch (error) {
    return next(error);
  }
});

router.put('/rates', async (req, res, next) => {
  const inputRates = Array.isArray(req.body?.rates) ? req.body.rates : null;
  if (!inputRates || inputRates.length === 0) {
    return res.status(400).json({ message: 'Provide at least one equipment rate.' });
  }

  const normalized = [];
  for (const item of inputRates) {
    const name = String(item?.equipmentName ?? '').trim().slice(0, 120);
    const rate = Number(item?.dailyRate);
    if (!name) {
      return res.status(400).json({ message: 'Equipment name cannot be empty.' });
    }
    if (!Number.isFinite(rate) || rate < 0 || rate > 9999999.99) {
      return res.status(400).json({
        message: `Enter a valid daily rent amount for ${name}.`,
      });
    }
    normalized.push({ name, rate: roundMoney(rate) });
  }

  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();
    for (const item of normalized) {
      await connection.execute(
        `INSERT INTO equipment_rates (user_id, equipment_name, daily_rate)
         VALUES (?, ?, ?)
         ON DUPLICATE KEY UPDATE daily_rate = VALUES(daily_rate)`,
        [req.user.id, item.name, item.rate],
      );
    }
    await connection.commit();
    const rates = await fetchRates(req.user.id);
    return res.json({ data: { rates, message: 'Equipment rates saved.' } });
  } catch (error) {
    await connection.rollback();
    return next(error);
  } finally {
    connection.release();
  }
});

router.delete('/rates/:id', async (req, res, next) => {
  const { id } = req.params;
  if (!/^\d+$/.test(id)) {
    return res.status(400).json({ message: 'Invalid rate identifier.' });
  }
  try {
    const [result] = await pool.execute(
      'DELETE FROM equipment_rates WHERE id = ? AND user_id = ?',
      [id, req.user.id],
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ message: 'Equipment rate not found.' });
    }
    return res.json({ data: { id: Number(id), message: 'Equipment rate removed.' } });
  } catch (error) {
    return next(error);
  }
});

router.get('/', async (req, res, next) => {
  try {
    const todayStr = localToday();
    const rates = await fetchRates(req.user.id);
    const rateMap = new Map(
      rates.map((r) => [r.equipmentName.toLowerCase(), r.dailyRate]),
    );

    const [rows] = await pool.execute(
      `SELECT id, equipment_name, quantity, supplier, site, daily_rate,
              start_date, return_date, total_days, total_rent, status,
              receipt_no, notes, created_at, updated_at
       FROM rentals
       WHERE user_id = ?
       ORDER BY created_at DESC, id DESC`,
      [req.user.id],
    );

    const records = rows.map((row) => mapRentalRow(row, todayStr));

    const receiptCounts = new Map();
    for (const record of records) {
      if (record.receiptNo) {
        receiptCounts.set(
          record.receiptNo,
          (receiptCounts.get(record.receiptNo) || 0) + 1,
        );
      }
    }
    for (const record of records) {
      record.receiptItemCount = record.receiptNo
        ? receiptCounts.get(record.receiptNo) || 1
        : 0;
    }

    const groups = new Map();
    for (const record of records) {
      const key = record.equipmentName.toLowerCase();
      if (!groups.has(key)) {
        groups.set(key, {
          equipmentName: record.equipmentName,
          dailyRate: rateMap.has(key) ? rateMap.get(key) : record.dailyRate,
          recordCount: 0,
          activeCount: 0,
          returnedCount: 0,
          totalQuantity: 0,
          activeRent: 0,
          returnedRent: 0,
          totalRent: 0,
          records: [],
        });
      }
      const group = groups.get(key);
      group.recordCount += 1;
      group.totalQuantity += record.quantity;
      if (record.status === 'returned') {
        group.returnedCount += 1;
        group.returnedRent = roundMoney(group.returnedRent + record.totalRent);
      } else {
        group.activeCount += 1;
        group.activeRent = roundMoney(group.activeRent + record.totalRent);
      }
      group.totalRent = roundMoney(group.totalRent + record.totalRent);
      group.records.push(record);
    }

    const equipmentSummary = Array.from(groups.values()).sort((a, b) =>
      compareEquipment(a.equipmentName, b.equipmentName),
    );

    const grandTotal = equipmentSummary.reduce(
      (acc, group) => ({
        recordCount: acc.recordCount + group.recordCount,
        activeCount: acc.activeCount + group.activeCount,
        returnedCount: acc.returnedCount + group.returnedCount,
        totalQuantity: acc.totalQuantity + group.totalQuantity,
        activeRent: roundMoney(acc.activeRent + group.activeRent),
        returnedRent: roundMoney(acc.returnedRent + group.returnedRent),
        totalRent: roundMoney(acc.totalRent + group.totalRent),
      }),
      {
        recordCount: 0,
        activeCount: 0,
        returnedCount: 0,
        totalQuantity: 0,
        activeRent: 0,
        returnedRent: 0,
        totalRent: 0,
      },
    );

    return res.json({
      data: {
        today: todayStr,
        rates,
        records,
        equipmentSummary,
        grandTotal,
      },
    });
  } catch (error) {
    return next(error);
  }
});

router.get('/receipts/:receiptNo', async (req, res, next) => {
  const receiptNo = String(req.params.receiptNo || '').trim().slice(0, 40);
  if (!receiptNo) {
    return res.status(400).json({ message: 'Invalid receipt number.' });
  }
  try {
    const todayStr = localToday();
    const [rows] = await pool.execute(
      `SELECT id, equipment_name, quantity, supplier, site, daily_rate,
              start_date, return_date, total_days, total_rent, status,
              receipt_no, notes, created_at, updated_at
       FROM rentals
       WHERE user_id = ? AND receipt_no = ?
       ORDER BY id ASC`,
      [req.user.id, receiptNo],
    );
    if (rows.length === 0) {
      return res.status(404).json({ message: 'Receipt not found.' });
    }
    const records = rows.map((row) => mapRentalRow(row, todayStr));
    return res.json({ data: { receipt: buildMultiReceipt(records), records } });
  } catch (error) {
    return next(error);
  }
});

router.post('/return-batch', async (req, res, next) => {
  const rawIds = Array.isArray(req.body?.ids) ? req.body.ids : null;
  if (!rawIds || rawIds.length === 0) {
    return res.status(400).json({ message: 'Select at least one rental to return.' });
  }

  const ids = [];
  const seen = new Set();
  for (const rawId of rawIds) {
    const parsed = String(rawId ?? '').trim();
    if (!/^\d+$/.test(parsed)) {
      return res.status(400).json({ message: 'Invalid rental identifier.' });
    }
    const num = Number(parsed);
    if (!seen.has(num)) {
      seen.add(num);
      ids.push(num);
    }
  }

  const todayStr = localToday();
  const returnDate = req.body?.returnDate
    ? String(req.body.returnDate).trim()
    : todayStr;
  if (!isValidDateStr(returnDate)) {
    return res.status(400).json({ message: 'Select a valid return date (YYYY-MM-DD).' });
  }
  const hasNotes = req.body?.notes !== undefined && req.body?.notes !== null;
  const noteText = hasNotes ? String(req.body.notes).trim().slice(0, 2000) : null;

  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();
    const placeholders = ids.map(() => '?').join(',');
    const [rows] = await connection.execute(
      `SELECT id, equipment_name, quantity, supplier, site, daily_rate,
              start_date, return_date, total_days, total_rent, status,
              receipt_no, notes
       FROM rentals
       WHERE user_id = ? AND id IN (${placeholders})
       ORDER BY id ASC
       FOR UPDATE`,
      [req.user.id, ...ids],
    );

    if (rows.length === 0) {
      await connection.rollback();
      return res.status(404).json({ message: 'No matching rental records found.' });
    }

    const activeRows = rows.filter(
      (r) => String(r.status || 'active').toLowerCase() !== 'returned',
    );
    if (activeRows.length === 0) {
      await connection.rollback();
      return res.status(400).json({
        message: 'Selected rental items are already returned.',
      });
    }

    const receiptNo = makeReceiptNo(activeRows[0].id);

    for (const row of activeRows) {
      const startDate = formatDate(row.start_date) || todayStr;
      const totalDays = calculateDays(startDate, returnDate);
      if (totalDays === null) {
        await connection.rollback();
        return res.status(400).json({
          message: `Return date cannot be before starting date (${startDate}) for ${row.equipment_name}.`,
        });
      }
      const quantity = Math.max(1, Number(row.quantity || 1));
      const dailyRate = roundMoney(row.daily_rate || 0);
      const totalRent = roundMoney(quantity * dailyRate * totalDays);
      const finalNotes = hasNotes
        ? (noteText || null)
        : (row.notes || null);

      await connection.execute(
        `UPDATE rentals
         SET status = 'returned',
             return_date = ?,
             total_days = ?,
             total_rent = ?,
             receipt_no = ?,
             notes = ?
         WHERE id = ? AND user_id = ?`,
        [returnDate, totalDays, totalRent, receiptNo, finalNotes, row.id, req.user.id],
      );
    }

    await connection.commit();

    const updatedPlaceholders = activeRows.map(() => '?').join(',');
    const [updatedRows] = await pool.execute(
      `SELECT id, equipment_name, quantity, supplier, site, daily_rate,
              start_date, return_date, total_days, total_rent, status,
              receipt_no, notes, created_at, updated_at
       FROM rentals
       WHERE user_id = ? AND id IN (${updatedPlaceholders})
       ORDER BY id ASC`,
      [req.user.id, ...activeRows.map((r) => r.id)],
    );
    const records = updatedRows.map((row) => mapRentalRow(row, todayStr));
    return res.json({
      data: {
        records,
        receipt: buildMultiReceipt(records),
        message: records.length > 1
          ? `${records.length} items returned under receipt ${receiptNo}.`
          : `Rental returned under receipt ${receiptNo}.`,
      },
    });
  } catch (error) {
    await connection.rollback();
    return next(error);
  } finally {
    connection.release();
  }
});

router.post('/batch', async (req, res, next) => {
  const rawItems = Array.isArray(req.body?.items) ? req.body.items : null;
  if (!rawItems || rawItems.length === 0) {
    return res.status(400).json({ message: 'Add at least one equipment item.' });
  }

  const supplier = String(req.body?.supplier ?? '').trim().slice(0, 180);
  const site = String(req.body?.site ?? '').trim().slice(0, 180);
  const startDate = String(req.body?.startDate ?? localToday()).trim();
  const status = String(req.body?.status ?? 'active').toLowerCase() === 'returned'
    ? 'returned'
    : 'active';
  const requestedReturnDate = req.body?.returnDate
    ? String(req.body.returnDate).trim()
    : localToday();
  const notes = String(req.body?.notes ?? '').trim().slice(0, 2000);

  if (!isValidDateStr(startDate)) {
    return res.status(400).json({ message: 'Select a valid starting date (YYYY-MM-DD).' });
  }

  const todayStr = localToday();
  const returnDate = status === 'returned' ? requestedReturnDate : null;
  let totalDays;
  if (status === 'returned') {
    if (!isValidDateStr(returnDate)) {
      return res.status(400).json({ message: 'Select a valid return date (YYYY-MM-DD).' });
    }
    totalDays = calculateDays(startDate, returnDate);
    if (totalDays === null) {
      return res.status(400).json({
        message: 'Return date cannot be before starting date.',
      });
    }
  } else {
    totalDays = calculateDays(startDate, todayStr, { allowFutureZero: true }) ?? 0;
  }

  const items = [];
  for (const raw of rawItems) {
    const equipmentName = String(raw?.equipmentName ?? '').trim().slice(0, 120);
    const quantity = Math.floor(Number(raw?.quantity));
    if (!equipmentName) {
      return res.status(400).json({ message: 'Select equipment for every row.' });
    }
    if (!Number.isFinite(quantity) || quantity < 1) {
      return res.status(400).json({
        message: `Quantity must be at least 1 for ${equipmentName}.`,
      });
    }
    items.push({ equipmentName, quantity });
  }

  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();
    const [rateRows] = await connection.execute(
      'SELECT equipment_name, daily_rate FROM equipment_rates WHERE user_id = ?',
      [req.user.id],
    );
    const rateMap = new Map(
      rateRows.map((r) => [r.equipment_name.toLowerCase(), roundMoney(r.daily_rate)]),
    );

    const insertedIds = [];
    for (const item of items) {
      const dailyRate = rateMap.has(item.equipmentName.toLowerCase())
        ? rateMap.get(item.equipmentName.toLowerCase())
        : 0;
      const totalRent = roundMoney(item.quantity * dailyRate * totalDays);
      const [result] = await connection.execute(
        `INSERT INTO rentals
           (user_id, equipment_name, quantity, supplier, site, daily_rate,
            start_date, return_date, total_days, total_rent, status, notes)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        [
          req.user.id,
          item.equipmentName,
          item.quantity,
          supplier,
          site,
          dailyRate,
          startDate,
          returnDate,
          totalDays,
          totalRent,
          status,
          notes || null,
        ],
      );
      insertedIds.push(Number(result.insertId));
    }

    if (status === 'returned' && insertedIds.length > 0) {
      const receiptNo = makeReceiptNo(insertedIds[0]);
      const placeholders = insertedIds.map(() => '?').join(',');
      await connection.execute(
        `UPDATE rentals SET receipt_no = ? WHERE user_id = ? AND id IN (${placeholders})`,
        [receiptNo, req.user.id, ...insertedIds],
      );
    }

    await connection.commit();

    const placeholders = insertedIds.map(() => '?').join(',');
    const [savedRows] = await pool.execute(
      `SELECT id, equipment_name, quantity, supplier, site, daily_rate,
              start_date, return_date, total_days, total_rent, status,
              receipt_no, notes, created_at, updated_at
       FROM rentals
       WHERE user_id = ? AND id IN (${placeholders})
       ORDER BY id ASC`,
      [req.user.id, ...insertedIds],
    );
    const records = savedRows.map((row) => mapRentalRow(row, todayStr));
    return res.status(201).json({
      data: {
        records,
        receipt: status === 'returned' ? buildMultiReceipt(records) : null,
        message: status === 'returned'
          ? `${records.length} ${records.length === 1 ? 'item' : 'items'} returned and receipt generated.`
          : `${records.length} ${records.length === 1 ? 'rental saved' : 'rentals saved'}.`,
      },
    });
  } catch (error) {
    await connection.rollback();
    return next(error);
  } finally {
    connection.release();
  }
});

router.post('/', async (req, res, next) => {
  const equipmentName = String(req.body?.equipmentName ?? '').trim().slice(0, 120);
  const quantity = Math.floor(Number(req.body?.quantity));
  const supplier = String(req.body?.supplier ?? '').trim().slice(0, 180);
  const site = String(req.body?.site ?? '').trim().slice(0, 180);
  const hasExplicitRate =
    req.body?.dailyRate !== undefined &&
    req.body?.dailyRate !== null &&
    req.body?.dailyRate !== '';
  const startDate = String(req.body?.startDate ?? localToday()).trim();
  const status = String(req.body?.status ?? 'active').toLowerCase() === 'returned'
    ? 'returned'
    : 'active';
  const requestedReturnDate = req.body?.returnDate
    ? String(req.body.returnDate).trim()
    : localToday();
  const notes = String(req.body?.notes ?? '').trim().slice(0, 2000);
  const saveRateToCatalog = hasExplicitRate && req.body?.saveRateToCatalog !== false;

  if (!equipmentName) {
    return res.status(400).json({ message: 'Select or enter equipment name.' });
  }
  if (!Number.isFinite(quantity) || quantity < 1) {
    return res.status(400).json({ message: 'Quantity must be at least 1.' });
  }
  if (hasExplicitRate) {
    const parsedRate = Number(req.body.dailyRate);
    if (!Number.isFinite(parsedRate) || parsedRate < 0) {
      return res.status(400).json({ message: 'Enter a valid per-day rent amount.' });
    }
  }
  if (!isValidDateStr(startDate)) {
    return res.status(400).json({ message: 'Select a valid starting date (YYYY-MM-DD).' });
  }

  const dailyRate = hasExplicitRate
    ? roundMoney(Number(req.body.dailyRate))
    : await lookupSavedRate(req.user.id, equipmentName, 0);
  const todayStr = localToday();
  const returnDate = status === 'returned' ? requestedReturnDate : null;

  let totalDays;
  if (status === 'returned') {
    if (!isValidDateStr(returnDate)) {
      return res.status(400).json({ message: 'Select a valid return date (YYYY-MM-DD).' });
    }
    totalDays = calculateDays(startDate, returnDate);
    if (totalDays === null) {
      return res.status(400).json({
        message: 'Return date cannot be before starting date.',
      });
    }
  } else {
    totalDays = calculateDays(startDate, todayStr, { allowFutureZero: true }) ?? 0;
  }

  const totalRent = roundMoney(quantity * dailyRate * totalDays);

  try {
    if (saveRateToCatalog) {
      await pool.execute(
        `INSERT INTO equipment_rates (user_id, equipment_name, daily_rate)
         VALUES (?, ?, ?)
         ON DUPLICATE KEY UPDATE daily_rate = VALUES(daily_rate)`,
        [req.user.id, equipmentName, dailyRate],
      );
    }

    const [result] = await pool.execute(
      `INSERT INTO rentals
         (user_id, equipment_name, quantity, supplier, site, daily_rate,
          start_date, return_date, total_days, total_rent, status, notes)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        req.user.id,
        equipmentName,
        quantity,
        supplier,
        site,
        dailyRate,
        startDate,
        returnDate,
        totalDays,
        totalRent,
        status,
        notes || null,
      ],
    );

    const insertedId = Number(result.insertId);
    let receiptNo = null;
    if (status === 'returned') {
      receiptNo = makeReceiptNo(insertedId);
      await pool.execute(
        'UPDATE rentals SET receipt_no = ? WHERE id = ? AND user_id = ?',
        [receiptNo, insertedId, req.user.id],
      );
    }

    const [rows] = await pool.execute(
      `SELECT id, equipment_name, quantity, supplier, site, daily_rate,
              start_date, return_date, total_days, total_rent, status,
              receipt_no, notes, created_at, updated_at
       FROM rentals
       WHERE id = ? AND user_id = ?`,
      [insertedId, req.user.id],
    );

    const record = mapRentalRow(rows[0], todayStr);
    return res.status(201).json({
      data: {
        record,
        receipt: status === 'returned' ? buildReceipt(record) : null,
        message: status === 'returned'
          ? 'Rental returned and receipt generated.'
          : 'Rental record saved.',
      },
    });
  } catch (error) {
    return next(error);
  }
});

router.put('/:id', async (req, res, next) => {
  const { id } = req.params;
  if (!/^\d+$/.test(id)) {
    return res.status(400).json({ message: 'Invalid rental identifier.' });
  }

  try {
    const [existingRows] = await pool.execute(
      'SELECT * FROM rentals WHERE id = ? AND user_id = ?',
      [id, req.user.id],
    );
    if (existingRows.length === 0) {
      return res.status(404).json({ message: 'Rental record not found.' });
    }
    const existing = existingRows[0];
    const todayStr = localToday();

    const equipmentName = String(
      req.body?.equipmentName ?? existing.equipment_name,
    ).trim().slice(0, 120);
    const quantity = Math.floor(
      Number(req.body?.quantity ?? existing.quantity),
    );
    const supplier = String(
      req.body?.supplier ?? existing.supplier ?? '',
    ).trim().slice(0, 180);
    const site = String(
      req.body?.site ?? existing.site ?? '',
    ).trim().slice(0, 180);
    const hasExplicitRate =
      req.body?.dailyRate !== undefined &&
      req.body?.dailyRate !== null &&
      req.body?.dailyRate !== '';
    const startDate = String(
      req.body?.startDate ?? formatDate(existing.start_date) ?? todayStr,
    ).trim();
    const statusInput = req.body?.status ?? existing.status;
    const status = String(statusInput).toLowerCase() === 'returned'
      ? 'returned'
      : 'active';
    const notes = String(
      req.body?.notes ?? existing.notes ?? '',
    ).trim().slice(0, 2000);
    const saveRateToCatalog = hasExplicitRate && req.body?.saveRateToCatalog !== false;

    if (!equipmentName) {
      return res.status(400).json({ message: 'Select or enter equipment name.' });
    }
    if (!Number.isFinite(quantity) || quantity < 1) {
      return res.status(400).json({ message: 'Quantity must be at least 1.' });
    }
    if (hasExplicitRate) {
      const parsedRate = Number(req.body.dailyRate);
      if (!Number.isFinite(parsedRate) || parsedRate < 0) {
        return res.status(400).json({ message: 'Enter a valid per-day rent amount.' });
      }
    }
    if (!isValidDateStr(startDate)) {
      return res.status(400).json({ message: 'Select a valid starting date (YYYY-MM-DD).' });
    }

    const dailyRate = hasExplicitRate
      ? roundMoney(Number(req.body.dailyRate))
      : await lookupSavedRate(req.user.id, equipmentName, existing.daily_rate);
    let returnDate = null;
    let totalDays = 0;
    let receiptNo = existing.receipt_no || null;

    if (status === 'returned') {
      returnDate = req.body?.returnDate
        ? String(req.body.returnDate).trim()
        : formatDate(existing.return_date) || todayStr;
      if (!isValidDateStr(returnDate)) {
        return res.status(400).json({ message: 'Select a valid return date (YYYY-MM-DD).' });
      }
      totalDays = calculateDays(startDate, returnDate);
      if (totalDays === null) {
        return res.status(400).json({
          message: 'Return date cannot be before starting date.',
        });
      }
      if (!receiptNo) receiptNo = makeReceiptNo(id);
    } else {
      totalDays = calculateDays(startDate, todayStr, { allowFutureZero: true }) ?? 0;
      receiptNo = null;
    }

    const totalRent = roundMoney(quantity * dailyRate * totalDays);

    if (saveRateToCatalog) {
      await pool.execute(
        `INSERT INTO equipment_rates (user_id, equipment_name, daily_rate)
         VALUES (?, ?, ?)
         ON DUPLICATE KEY UPDATE daily_rate = VALUES(daily_rate)`,
        [req.user.id, equipmentName, dailyRate],
      );
    }

    await pool.execute(
      `UPDATE rentals
       SET equipment_name = ?,
           quantity = ?,
           supplier = ?,
           site = ?,
           daily_rate = ?,
           start_date = ?,
           return_date = ?,
           total_days = ?,
           total_rent = ?,
           status = ?,
           receipt_no = ?,
           notes = ?
       WHERE id = ? AND user_id = ?`,
      [
        equipmentName,
        quantity,
        supplier,
        site,
        dailyRate,
        startDate,
        returnDate,
        totalDays,
        totalRent,
        status,
        receiptNo,
        notes || null,
        id,
        req.user.id,
      ],
    );

    const [updatedRows] = await pool.execute(
      `SELECT id, equipment_name, quantity, supplier, site, daily_rate,
              start_date, return_date, total_days, total_rent, status,
              receipt_no, notes, created_at, updated_at
       FROM rentals
       WHERE id = ? AND user_id = ?`,
      [id, req.user.id],
    );

    const record = mapRentalRow(updatedRows[0], todayStr);
    return res.json({
      data: {
        record,
        receipt: status === 'returned' ? buildReceipt(record) : null,
        message: status === 'returned'
          ? 'Rental updated and receipt ready.'
          : 'Rental record updated.',
      },
    });
  } catch (error) {
    return next(error);
  }
});

router.post('/:id/return', async (req, res, next) => {
  const { id } = req.params;
  if (!/^\d+$/.test(id)) {
    return res.status(400).json({ message: 'Invalid rental identifier.' });
  }

  try {
    const [rows] = await pool.execute(
      'SELECT * FROM rentals WHERE id = ? AND user_id = ?',
      [id, req.user.id],
    );
    if (rows.length === 0) {
      return res.status(404).json({ message: 'Rental record not found.' });
    }

    const existing = rows[0];
    const todayStr = localToday();
    const startDate = formatDate(existing.start_date) || todayStr;
    const returnDate = req.body?.returnDate
      ? String(req.body.returnDate).trim()
      : todayStr;

    if (!isValidDateStr(returnDate)) {
      return res.status(400).json({ message: 'Select a valid return date (YYYY-MM-DD).' });
    }

    const totalDays = calculateDays(startDate, returnDate);
    if (totalDays === null) {
      return res.status(400).json({
        message: 'Return date cannot be before starting date.',
      });
    }

    const quantity = Math.max(1, Number(existing.quantity || 1));
    const dailyRate = roundMoney(existing.daily_rate || 0);
    const totalRent = roundMoney(quantity * dailyRate * totalDays);
    const receiptNo = existing.receipt_no || makeReceiptNo(id);
    const notes = req.body?.notes !== undefined
      ? String(req.body.notes).trim().slice(0, 2000)
      : existing.notes;

    await pool.execute(
      `UPDATE rentals
       SET status = 'returned',
           return_date = ?,
           total_days = ?,
           total_rent = ?,
           receipt_no = ?,
           notes = ?
       WHERE id = ? AND user_id = ?`,
      [returnDate, totalDays, totalRent, receiptNo, notes || null, id, req.user.id],
    );

    const [updatedRows] = await pool.execute(
      `SELECT id, equipment_name, quantity, supplier, site, daily_rate,
              start_date, return_date, total_days, total_rent, status,
              receipt_no, notes, created_at, updated_at
       FROM rentals
       WHERE id = ? AND user_id = ?`,
      [id, req.user.id],
    );

    const record = mapRentalRow(updatedRows[0], todayStr);
    return res.json({
      data: {
        record,
        receipt: buildReceipt(record),
        message: 'Rental returned and receipt generated.',
      },
    });
  } catch (error) {
    return next(error);
  }
});

router.delete('/:id', async (req, res, next) => {
  const { id } = req.params;
  if (!/^\d+$/.test(id)) {
    return res.status(400).json({ message: 'Invalid rental identifier.' });
  }

  try {
    const [result] = await pool.execute(
      'DELETE FROM rentals WHERE id = ? AND user_id = ?',
      [id, req.user.id],
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ message: 'Rental record not found.' });
    }
    return res.json({ data: { id: Number(id), message: 'Rental deleted.' } });
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
