const express = require('express');
const pool = require('../db');
const requireAuth = require('../middleware/auth');

const router = express.Router();
router.use(requireAuth);

router.get('/', async (req, res, next) => {
  try {
    const userId = req.user.id;
    const [siteRows] = await pool.execute(
      `SELECT id,
              COALESCE(JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Project name"')), title) AS name,
              COALESCE(JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Location"')), '') AS location,
              COALESCE(JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Budget"')), '') AS budget,
              COALESCE(JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Deadline"')), '') AS deadline,
              COALESCE(JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Client"')), '') AS client,
              JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Progress (%)"')) AS progress,
              status
       FROM module_records
       WHERE user_id = ? AND module_slug = 'sites-projects'
       ORDER BY created_at DESC`,
      [userId],
    );
    const [[workerRow]] = await pool.execute(
      `SELECT COUNT(DISTINCT JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Worker name"'))) AS total
       FROM module_records
       WHERE user_id = ? AND module_slug = 'attendance'`,
      [userId],
    );
    const [[attendanceRow]] = await pool.execute(
      `SELECT COUNT(*) AS total,
              SUM(CASE
                WHEN LOWER(JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Attendance status"'))) = 'present'
                THEN 1 ELSE 0
              END) AS present
       FROM module_records
       WHERE user_id = ? AND module_slug = 'attendance' AND record_date = CURRENT_DATE`,
      [userId],
    );
    const [[expenseRow]] = await pool.execute(
      `SELECT COALESCE(SUM(amount), 0) AS total
       FROM module_records
       WHERE user_id = ? AND module_slug = 'expenditure'
         AND record_date >= DATE_FORMAT(CURRENT_DATE, '%Y-%m-01')`,
      [userId],
    );
    const [[rentalRow]] = await pool.execute(
      `SELECT COUNT(*) AS total
       FROM module_records
       WHERE user_id = ? AND module_slug = 'rent'
         AND COALESCE(status, 'active') <> 'returned'`,
      [userId],
    );
    const [[paymentRow]] = await pool.execute(
      `SELECT COALESCE(SUM(amount), 0) AS total
       FROM module_records
       WHERE user_id = ? AND module_slug = 'labour-payments' AND status = 'pending'`,
      [userId],
    );
    const [transactionRows] = await pool.execute(
      `SELECT title, amount, module_slug, record_date
       FROM module_records
       WHERE user_id = ? AND module_slug IN ('expenditure', 'purchase', 'labour-payments')
       ORDER BY created_at DESC
       LIMIT 4`,
      [userId],
    );
    const [activityRows] = await pool.execute(
      `SELECT title, record_date
       FROM module_records
       WHERE user_id = ? AND module_slug = 'daily-site-report'
       ORDER BY created_at DESC
       LIMIT 4`,
      [userId],
    );
    const [returnRows] = await pool.execute(
      `SELECT title, status, JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Return date"')) AS return_date,
              JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Quantity"')) AS quantity
       FROM module_records
       WHERE user_id = ? AND module_slug = 'rent'
         AND COALESCE(status, 'active') <> 'returned'
       ORDER BY created_at DESC
       LIMIT 4`,
      [userId],
    );
    const [lowStockRows] = await pool.execute(
      `SELECT title, JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Quantity"')) AS quantity,
              JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Godown"')) AS godown
       FROM module_records
       WHERE user_id = ? AND module_slug = 'inventory'
         AND LOWER(COALESCE(status, '')) IN ('low stock', 'out of stock')
       ORDER BY created_at DESC
       LIMIT 4`,
      [userId],
    );
    const [pendingRows] = await pool.execute(
      `SELECT title, module_slug, status, amount
       FROM module_records
       WHERE user_id = ? AND (
         status IN ('pending', 'low stock', 'out of stock', 'due soon', 'damaged') OR
         (module_slug = 'rental-returns' AND COALESCE(status, 'pending') <> 'returned')
       )
       ORDER BY created_at DESC
       LIMIT 6`,
      [userId],
    );

    const totalAttendance = Number(attendanceRow.total || 0);
    const attendance = totalAttendance
      ? `${Math.round((Number(attendanceRow.present || 0) / totalAttendance) * 100)}%`
      : '—';
    const currency = (amount) =>
      `₹${Number(amount || 0).toLocaleString('en-IN', { maximumFractionDigits: 0 })}`;

    return res.json({
      data: {
        stats: {
          activeSites: siteRows.filter((site) => site.status !== 'completed').length,
          workers: Number(workerRow.total || 0),
          attendance,
          expenses: currency(expenseRow.total),
          rentals: Number(rentalRow.total || 0),
          pendingPayments: currency(paymentRow.total),
        },
        sites: siteRows.map((site) => ({
          id: String(site.id),
          name: site.name,
          location: site.location,
          status: site.status || 'In progress',
          budget: site.budget ? currency(String(site.budget).replace(/[^\d.-]/g, '')) : null,
          deadline: site.deadline || null,
          client: site.client || null,
          progress: site.progress !== null && site.progress !== '' ? Number(site.progress) : null,
        })),
        transactions: transactionRows.map((row) => ({
          title: row.title,
          subtitle: `${row.module_slug.replaceAll('-', ' ')} · ${row.record_date}`,
          amount: row.amount === null ? null : `− ${currency(row.amount)}`,
        })),
        activities: activityRows.map((row) => ({
          title: row.title,
          subtitle: `Daily site report · ${row.record_date}`,
        })),
        upcomingReturns: returnRows.map((row) => ({
          title: row.title,
          subtitle: `${row.quantity ? `${row.quantity} pcs · ` : ''}${row.return_date || row.status || 'Active'}`,
        })),
        lowStockAlerts: lowStockRows.map((row) => ({
          title: row.title,
          subtitle: `${row.quantity ? `${row.quantity} remaining · ` : ''}${row.godown || 'Godown'}`,
        })),
        pendingItems: pendingRows.map((row) => ({
          title: row.title,
          subtitle: `${row.module_slug.replaceAll('-', ' ')}${row.status ? ` · ${row.status}` : ''}`,
          amount: row.amount === null ? null : currency(row.amount),
        })),
      },
    });
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
