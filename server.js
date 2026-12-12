const path = require('path');
const express = require('express');
const db = require('./db');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));

const ALLOWED_VIEWS = new Set([
  'vw_complete_booking_details',
  'vw_customer_ride_history',
  'vw_driver_ride_history',
  'vw_active_rides',
  'vw_completed_rides',
  'vw_payment_history',
  'vw_admin_dashboard',
  'vw_revenue_summary',
]);

// Helper to wrap async route handlers
const asyncHandler = (fn) => (req, res, next) =>
  Promise.resolve(fn(req, res, next)).catch((err) => {
    console.error(err);
    res.status(400).json({ error: err.message || 'Database operation failed' });
  });

// Health & Dashboard
app.get('/api/dashboard', asyncHandler(async (req, res) => {
  const [kpiRes, revRes, activeRes, recentPaymentsRes, complaintsRes] = await Promise.all([
    db.query('SELECT * FROM vw_admin_dashboard'),
    db.query('SELECT * FROM vw_revenue_summary'),
    db.query('SELECT * FROM vw_active_rides ORDER BY requested_at DESC'),
    db.query('SELECT * FROM vw_payment_history LIMIT 10'),
    db.query(`
      SELECT cp.*, c.full_name AS customer_name, d.full_name AS driver_name
      FROM complaints cp
      JOIN customers c ON cp.customer_id = c.customer_id
      LEFT JOIN drivers d ON cp.driver_id = d.driver_id
      ORDER BY cp.created_at DESC
    `),
  ]);

  res.json({
    kpis: kpiRes.rows[0],
    revenueSummary: revRes.rows,
    activeRides: activeRes.rows,
    recentPayments: recentPaymentsRes.rows,
    complaints: complaintsRes.rows,
  });
}));

// Categories
app.get('/api/categories', asyncHandler(async (req, res) => {
  const result = await db.query('SELECT * FROM ride_categories ORDER BY category_id');
  res.json(result.rows);
}));

// Customers
app.get('/api/customers', asyncHandler(async (req, res) => {
  const result = await db.query(`
    SELECT c.*,
      (SELECT COUNT(*)::int FROM rides r WHERE r.customer_id = c.customer_id) AS total_rides
    FROM customers c
    ORDER BY c.customer_id
  `);
  res.json(result.rows);
}));

// Drivers (with vehicle, category, latest location, and earnings)
app.get('/api/drivers', asyncHandler(async (req, res) => {
  const result = await db.query(`
    SELECT
      d.driver_id, d.full_name, d.email, d.phone_number, d.license_number,
      d.availability_status, d.avg_rating, d.total_trips, d.account_status,
      v.vehicle_id, v.registration_number, v.model_name, v.color, v.manufacturing_year,
      rc.category_id, rc.category_name,
      dl.current_area, dl.latitude, dl.longitude,
      e.completed_rides, e.gross_fare_total, e.platform_fee_20pct, e.net_driver_earnings
    FROM drivers d
    LEFT JOIN vehicles v ON d.driver_id = v.driver_id
    LEFT JOIN ride_categories rc ON v.category_id = rc.category_id
    LEFT JOIN LATERAL (
      SELECT current_area, latitude, longitude
      FROM driver_locations
      WHERE driver_id = d.driver_id
      ORDER BY updated_at DESC
      LIMIT 1
    ) dl ON TRUE
    LEFT JOIN LATERAL fn_calculate_driver_earnings(d.driver_id) e ON TRUE
    ORDER BY d.driver_id
  `);
  res.json(result.rows);
}));

// Update driver availability (Available / Offline)
app.patch('/api/drivers/:id/availability', asyncHandler(async (req, res) => {
  const driverId = Number(req.params.id);
  const { availability_status } = req.body;
  const result = await db.query(
    `UPDATE drivers SET availability_status = $1 WHERE driver_id = $2 RETURNING *`,
    [availability_status, driverId]
  );
  if (!result.rows.length) return res.status(404).json({ error: 'Driver not found' });
  res.json(result.rows[0]);
}));

// Fare Estimate using fn_estimate_fare
app.get('/api/fare-estimate', asyncHandler(async (req, res) => {
  const categoryId = Number(req.query.categoryId || 1);
  const distanceKm = Number(req.query.distanceKm || 5);
  const durationMin = Number(req.query.durationMin || 15);
  const surge = Number(req.query.surge || 1.0);

  const result = await db.query(
    `SELECT fn_estimate_fare($1::integer, $2::numeric, $3::integer, $4::numeric) AS estimated_fare`,
    [categoryId, distanceKm, durationMin, surge]
  );
  res.json({ estimated_fare: Number(result.rows[0].estimated_fare) });
}));

// List all rides via vw_complete_booking_details + rating
app.get('/api/rides', asyncHandler(async (req, res) => {
  const { status, customerId, driverId } = req.query;
  const clauses = [];
  const params = [];

  if (status) {
    params.push(status);
    clauses.push(`v.ride_status = $${params.length}`);
  }
  if (customerId) {
    params.push(Number(customerId));
    clauses.push(`v.customer_id = $${params.length}`);
  }
  if (driverId) {
    params.push(Number(driverId));
    clauses.push(`v.driver_id = $${params.length}`);
  }

  const whereSql = clauses.length ? `WHERE ${clauses.join(' AND ')}` : '';
  const result = await db.query(`
    SELECT v.*, rt.score AS rating_score, rt.feedback AS rating_feedback,
           c.cancellation_fee, c.cancelled_by, c.reason AS cancel_reason
    FROM vw_complete_booking_details v
    LEFT JOIN ratings rt ON v.ride_id = rt.ride_id
    LEFT JOIN cancellations c ON v.ride_id = c.ride_id
    ${whereSql}
    ORDER BY v.ride_id DESC
  `, params);

  res.json(result.rows);
}));

// Single ride full audit details
app.get('/api/rides/:id', asyncHandler(async (req, res) => {
  const rideId = Number(req.params.id);
  const [rideRes, historyRes, fareRes, paymentsRes, txnsRes, cancelRes, ratingRes] = await Promise.all([
    db.query(`SELECT * FROM vw_complete_booking_details WHERE ride_id = $1`, [rideId]),
    db.query(`SELECT * FROM ride_status_history WHERE ride_id = $1 ORDER BY history_id ASC`, [rideId]),
    db.query(`SELECT * FROM fare_details WHERE ride_id = $1`, [rideId]),
    db.query(`SELECT * FROM payments WHERE ride_id = $1 ORDER BY payment_id DESC`, [rideId]),
    db.query(`
      SELECT pt.* FROM payment_transactions pt
      JOIN payments p ON pt.payment_id = p.payment_id
      WHERE p.ride_id = $1 ORDER BY pt.transaction_id ASC
    `, [rideId]),
    db.query(`SELECT * FROM cancellations WHERE ride_id = $1`, [rideId]),
    db.query(`SELECT * FROM ratings WHERE ride_id = $1`, [rideId]),
  ]);

  if (!rideRes.rows.length) return res.status(404).json({ error: 'Ride not found' });

  res.json({
    ride: rideRes.rows[0],
    statusHistory: historyRes.rows,
    fareDetails: fareRes.rows[0] || null,
    payments: paymentsRes.rows,
    paymentTransactions: txnsRes.rows,
    cancellation: cancelRes.rows[0] || null,
    rating: ratingRes.rows[0] || null,
  });
}));

// Create Booking -> sp_create_booking
app.post('/api/rides', asyncHandler(async (req, res) => {
  const { customerId, categoryId, pickupLocation, dropLocation, distanceKm, durationMin } = req.body;
  const result = await db.query(
    `CALL sp_create_booking($1::integer, $2::integer, $3::varchar, $4::varchar, $5::numeric, $6::integer, NULL)`,
    [Number(customerId), Number(categoryId), pickupLocation, dropLocation, Number(distanceKm), Number(durationMin)]
  );
  const rideId = result.rows[0].p_ride_id;
  const created = await db.query(`SELECT * FROM vw_complete_booking_details WHERE ride_id = $1`, [rideId]);
  res.status(201).json(created.rows[0]);
}));

// Assign Driver -> sp_assign_driver
app.post('/api/rides/:id/assign', asyncHandler(async (req, res) => {
  const rideId = Number(req.params.id);
  const { driverId } = req.body;
  await db.query(`CALL sp_assign_driver($1::integer, $2::integer)`, [rideId, Number(driverId)]);
  const updated = await db.query(`SELECT * FROM vw_complete_booking_details WHERE ride_id = $1`, [rideId]);
  res.json(updated.rows[0]);
}));

// Driver Respond (Accept/Reject) -> sp_driver_respond
app.post('/api/rides/:id/respond', asyncHandler(async (req, res) => {
  const rideId = Number(req.params.id);
  const { driverId, accept } = req.body;
  await db.query(`CALL sp_driver_respond($1::integer, $2::integer, $3::boolean)`, [rideId, Number(driverId), Boolean(accept)]);
  const updated = await db.query(`SELECT * FROM vw_complete_booking_details WHERE ride_id = $1`, [rideId]);
  res.json(updated.rows[0]);
}));

// Start Ride -> sp_start_ride
app.post('/api/rides/:id/start', asyncHandler(async (req, res) => {
  const rideId = Number(req.params.id);
  const { driverId } = req.body;
  await db.query(`CALL sp_start_ride($1::integer, $2::integer)`, [rideId, Number(driverId)]);
  const updated = await db.query(`SELECT * FROM vw_complete_booking_details WHERE ride_id = $1`, [rideId]);
  res.json(updated.rows[0]);
}));

// Complete Ride -> sp_complete_ride
app.post('/api/rides/:id/complete', asyncHandler(async (req, res) => {
  const rideId = Number(req.params.id);
  const { driverId, actualDistanceKm, surge = 1.0, discount = 0.0 } = req.body;
  await db.query(
    `CALL sp_complete_ride($1::integer, $2::integer, $3::numeric, $4::numeric, $5::numeric)`,
    [rideId, Number(driverId), actualDistanceKm ? Number(actualDistanceKm) : null, Number(surge), Number(discount)]
  );
  const updated = await db.query(`SELECT * FROM vw_complete_booking_details WHERE ride_id = $1`, [rideId]);
  res.json(updated.rows[0]);
}));

// Cancel Ride -> sp_cancel_booking
app.post('/api/rides/:id/cancel', asyncHandler(async (req, res) => {
  const rideId = Number(req.params.id);
  const { cancelledBy = 'Customer', reason = 'Cancelled by user' } = req.body;
  await db.query(
    `CALL sp_cancel_booking($1::integer, $2::varchar, $3::text)`,
    [rideId, cancelledBy, reason]
  );
  const updated = await db.query(`SELECT * FROM vw_complete_booking_details WHERE ride_id = $1`, [rideId]);
  res.json(updated.rows[0]);
}));

// Process Payment -> sp_process_payment
app.post('/api/rides/:id/pay', asyncHandler(async (req, res) => {
  const rideId = Number(req.params.id);
  const { customerId, paymentMethod = 'UPI', simulateFail = false } = req.body;
  await db.query(
    `CALL sp_process_payment($1::integer, $2::integer, $3::varchar, $4::boolean, NULL)`,
    [rideId, Number(customerId), paymentMethod, Boolean(simulateFail)]
  );
  const payments = await db.query(`SELECT * FROM payments WHERE ride_id = $1 ORDER BY payment_id DESC`, [rideId]);
  res.json({ payment: payments.rows[0] });
}));

// Submit Rating -> triggers trg_update_driver_avg_rating
app.post('/api/rides/:id/rate', asyncHandler(async (req, res) => {
  const rideId = Number(req.params.id);
  const { customerId, driverId, score, feedback = '' } = req.body;
  const result = await db.query(
    `INSERT INTO ratings (ride_id, customer_id, driver_id, score, feedback) VALUES ($1, $2, $3, $4, $5) RETURNING *`,
    [rideId, Number(customerId), Number(driverId), Number(score), feedback]
  );
  res.status(201).json(result.rows[0]);
}));

// Complaints
app.get('/api/complaints', asyncHandler(async (req, res) => {
  const result = await db.query(`
    SELECT cp.*, c.full_name AS customer_name, d.full_name AS driver_name
    FROM complaints cp
    JOIN customers c ON cp.customer_id = c.customer_id
    LEFT JOIN drivers d ON cp.driver_id = d.driver_id
    ORDER BY cp.created_at DESC
  `);
  res.json(result.rows);
}));

app.post('/api/complaints', asyncHandler(async (req, res) => {
  const { rideId, customerId, driverId, category, description } = req.body;
  const result = await db.query(
    `INSERT INTO complaints (ride_id, customer_id, driver_id, category, description)
     VALUES ($1, $2, $3, $4, $5) RETURNING *`,
    [Number(rideId), Number(customerId), driverId ? Number(driverId) : null, category, description]
  );
  res.status(201).json(result.rows[0]);
}));

app.patch('/api/complaints/:id', asyncHandler(async (req, res) => {
  const complaintId = Number(req.params.id);
  const { resolution_status } = req.body;
  const resolvedAt = ['Resolved', 'Closed'].includes(resolution_status) ? 'CURRENT_TIMESTAMP' : 'NULL';
  const result = await db.query(
    `UPDATE complaints SET resolution_status = $1, resolved_at = ${resolvedAt} WHERE complaint_id = $2 RETURNING *`,
    [resolution_status, complaintId]
  );
  if (!result.rows.length) return res.status(404).json({ error: 'Complaint not found' });
  res.json(result.rows[0]);
}));

// Query any of the 8 SQL views
app.get('/api/views/:viewName', asyncHandler(async (req, res) => {
  const { viewName } = req.params;
  if (!ALLOWED_VIEWS.has(viewName)) {
    return res.status(400).json({ error: `Unknown view: ${viewName}` });
  }
  const result = await db.query(`SELECT * FROM ${viewName} LIMIT 100`);
  res.json({ view: viewName, rows: result.rows });
}));

// Interactive ACID & Trigger Demos
app.post('/api/acid-demo', asyncHandler(async (req, res) => {
  const { demo } = req.body;

  if (demo === 'atomicity-rollback') {
    const beforeCount = (await db.query('SELECT COUNT(*)::int AS cnt FROM rides')).rows[0].cnt;
    let errorMsg = '';
    try {
      await db.transaction(async (tx) => {
        const created = await tx.query(
          `CALL sp_create_booking(1, 3, 'SIT Campus, Tumakuru', 'Kempegowda Airport', 75.0, 90, NULL)`
        );
        const newRideId = created.rows[0].p_ride_id;
        // Driver 10 is Offline -> sp_assign_driver raises exception -> transaction rolls back!
        await tx.query(`CALL sp_assign_driver($1, 10)`, [newRideId]);
      });
    } catch (err) {
      errorMsg = err.message;
    }
    const afterCount = (await db.query('SELECT COUNT(*)::int AS cnt FROM rides')).rows[0].cnt;
    return res.json({
      demo,
      title: 'Atomicity (All-or-Nothing Rollback)',
      beforeCount,
      afterCount,
      rolledBack: beforeCount === afterCount,
      errorCaught: errorMsg,
      explanation: 'sp_create_booking succeeded inside BEGIN, then sp_assign_driver failed because Driver 10 is Offline. PostgreSQL rolled back the entire transaction so no orphaned ride was left behind.',
    });
  }

  if (demo === 'invalid-transition') {
    const completed = await db.query(`SELECT ride_id, status FROM rides WHERE status = 'Completed' LIMIT 1`);
    const ride = completed.rows[0];
    let errorMsg = '';
    try {
      await db.query(`UPDATE rides SET status = 'Requested' WHERE ride_id = $1`, [ride.ride_id]);
    } catch (err) {
      errorMsg = err.message;
    }
    return res.json({
      demo,
      title: 'Consistency (Trigger Guard on Invalid Transition)',
      rideId: ride.ride_id,
      originalStatus: ride.status,
      attemptedStatus: 'Requested',
      errorCaught: errorMsg,
      explanation: 'Trigger trg_guard_ride_status_transition intercepted the illegal Completed -> Requested state transition and raised an exception.',
    });
  }

  if (demo === 'duplicate-payment') {
    const paid = await db.query(`SELECT ride_id, customer_id FROM payments WHERE payment_status = 'Success' LIMIT 1`);
    const row = paid.rows[0];
    let errorMsg = '';
    try {
      await db.query(`CALL sp_process_payment($1, $2, 'UPI', FALSE, NULL)`, [row.ride_id, row.customer_id]);
    } catch (err) {
      errorMsg = err.message;
    }
    return res.json({
      demo,
      title: 'Consistency & Concurrency (Duplicate Payment Prevention)',
      rideId: row.ride_id,
      errorCaught: errorMsg,
      explanation: 'Both sp_process_payment and partial unique index uq_one_successful_payment_per_ride prevent double-charging a completed ride.',
    });
  }

  res.status(400).json({ error: 'Unknown demo type' });
}));

// Read-only SQL Playground for live DBMS viva inspection
app.post('/api/sql', asyncHandler(async (req, res) => {
  const { sql } = req.body;
  if (!sql || !sql.trim()) return res.status(400).json({ error: 'SQL query is required' });
  const trimmed = sql.trim();
  if (!/^(SELECT|WITH|EXPLAIN)\b/i.test(trimmed)) {
    return res.status(400).json({ error: 'SQL Playground only allows read-only SELECT / WITH / EXPLAIN queries. Use the app tabs to run stored procedures.' });
  }
  const result = await db.query(trimmed);
  res.json({ rows: result.rows, rowCount: result.rows.length });
}));

// Reset database to initial 02..07 state
app.post('/api/reset', asyncHandler(async (req, res) => {
  await db.resetDb();
  res.json({ message: 'Database reset to initial sample data.' });
}));

// Fallback to index.html
app.use((req, res) => {
  res.sendFile(path.join(__dirname, 'public', 'index.html'));
});

// Boot database then start server
db.getDb()
  .then(() => {
    app.listen(PORT, () => {
      console.log(`Taxi Booking & Transaction Management System running at http://localhost:${PORT}`);
    });
  })
  .catch((err) => {
    console.error('Failed to initialize database:', err);
    process.exit(1);
  });
