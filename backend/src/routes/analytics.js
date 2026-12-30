const express = require('express');
const pool = require('../db');
const requireAuth = require('../middleware/auth');

const router = express.Router();
router.use(requireAuth);

router.get('/', async (req, res, next) => {
  try {
    const [rows] = await pool.execute(
      `SELECT DATE_FORMAT(record_date, '%Y-%m') AS month,
              SUM(CASE WHEN module_slug = 'expenditure' THEN COALESCE(amount, 0) ELSE 0 END) AS expenses,
              SUM(CASE WHEN module_slug = 'purchase' THEN COALESCE(amount, 0) ELSE 0 END) AS purchases,
              SUM(CASE
                WHEN module_slug = 'attendance'
                  AND LOWER(JSON_UNQUOTE(JSON_EXTRACT(payload, '$."Attendance status"'))) = 'present'
                THEN 1 ELSE 0
              END) AS present,
              SUM(CASE WHEN module_slug = 'attendance' THEN 1 ELSE 0 END) AS attendanceTotal
       FROM module_records
       WHERE user_id = ?
         AND record_date >= DATE_SUB(CURRENT_DATE, INTERVAL 11 MONTH)
         AND module_slug IN ('expenditure', 'purchase', 'attendance')
       GROUP BY DATE_FORMAT(record_date, '%Y-%m')
       ORDER BY month`,
      [req.user.id],
    );
    return res.json({
      data: {
        months: rows.map((row) => ({
          month: row.month,
          expenses: Number(row.expenses || 0),
          purchases: Number(row.purchases || 0),
          present: Number(row.present || 0),
          attendanceTotal: Number(row.attendanceTotal || 0),
        })),
      },
    });
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
