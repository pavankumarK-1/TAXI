-- ============================================================================
-- FILE: 06_views.sql
-- PURPOSE: Create 8 analytical and operational views for Customers, Drivers,
--          and Admins.
-- EXECUTE ON: taxibookingdb
-- ============================================================================

-- 1. Complete Booking Details
CREATE OR REPLACE VIEW vw_complete_booking_details AS
SELECT
    r.ride_id,
    c.customer_id,
    c.full_name AS customer_name,
    c.phone_number AS customer_phone,
    rc.category_name,
    r.pickup_location,
    r.drop_location,
    r.estimated_distance_km,
    r.estimated_fare,
    r.status AS ride_status,
    d.driver_id,
    d.full_name AS driver_name,
    v.registration_number AS vehicle_number,
    v.model_name AS vehicle_model,
    fd.total_fare AS final_fare,
    p.payment_method,
    p.payment_status,
    r.requested_at,
    r.started_at,
    r.completed_at
FROM rides r
JOIN customers c ON r.customer_id = c.customer_id
JOIN ride_categories rc ON r.category_id = rc.category_id
LEFT JOIN driver_assignments da
    ON r.ride_id = da.ride_id
    AND da.assignment_status IN ('Pending', 'Accepted', 'Completed')
LEFT JOIN drivers d ON da.driver_id = d.driver_id
LEFT JOIN vehicles v ON da.vehicle_id = v.vehicle_id
LEFT JOIN fare_details fd ON r.ride_id = fd.ride_id
LEFT JOIN payments p ON r.ride_id = p.ride_id AND p.payment_status = 'Success';

-- 2. Customer Ride History
CREATE OR REPLACE VIEW vw_customer_ride_history AS
SELECT
    c.customer_id,
    c.full_name AS customer_name,
    r.ride_id,
    rc.category_name,
    r.pickup_location,
    r.drop_location,
    r.status,
    COALESCE(fd.total_fare, r.estimated_fare) AS fare_amount,
    COALESCE(p.payment_status, 'Unpaid') AS payment_status,
    rt.score AS rating_given,
    r.requested_at
FROM customers c
JOIN rides r ON c.customer_id = r.customer_id
JOIN ride_categories rc ON r.category_id = rc.category_id
LEFT JOIN fare_details fd ON r.ride_id = fd.ride_id
LEFT JOIN payments p ON r.ride_id = p.ride_id AND p.payment_status = 'Success'
LEFT JOIN ratings rt ON r.ride_id = rt.ride_id
ORDER BY r.requested_at DESC;

-- 3. Driver Ride History
CREATE OR REPLACE VIEW vw_driver_ride_history AS
SELECT
    d.driver_id,
    d.full_name AS driver_name,
    v.registration_number,
    r.ride_id,
    c.full_name AS customer_name,
    r.pickup_location,
    r.drop_location,
    da.assignment_status,
    r.status AS ride_status,
    COALESCE(fd.total_fare, r.estimated_fare) AS total_fare,
    ROUND(COALESCE(fd.total_fare, 0) * 0.80, 2) AS driver_share,
    r.requested_at
FROM drivers d
JOIN driver_assignments da ON d.driver_id = da.driver_id
JOIN vehicles v ON da.vehicle_id = v.vehicle_id
JOIN rides r ON da.ride_id = r.ride_id
JOIN customers c ON r.customer_id = c.customer_id
LEFT JOIN fare_details fd ON r.ride_id = fd.ride_id
ORDER BY r.requested_at DESC;

-- 4. Active Rides (Requested, Assigned, Accepted, Ongoing)
CREATE OR REPLACE VIEW vw_active_rides AS
SELECT
    r.ride_id,
    c.full_name AS customer_name,
    rc.category_name,
    r.pickup_location,
    r.drop_location,
    r.status,
    d.full_name AS assigned_driver,
    v.registration_number,
    r.requested_at,
    r.started_at
FROM rides r
JOIN customers c ON r.customer_id = c.customer_id
JOIN ride_categories rc ON r.category_id = rc.category_id
LEFT JOIN driver_assignments da
    ON r.ride_id = da.ride_id AND da.assignment_status IN ('Pending', 'Accepted')
LEFT JOIN drivers d ON da.driver_id = d.driver_id
LEFT JOIN vehicles v ON da.vehicle_id = v.vehicle_id
WHERE r.status IN ('Requested', 'Assigned', 'Accepted', 'Ongoing');

-- 5. Completed Rides
CREATE OR REPLACE VIEW vw_completed_rides AS
SELECT
    r.ride_id,
    c.full_name AS customer_name,
    d.full_name AS driver_name,
    rc.category_name,
    r.pickup_location,
    r.drop_location,
    r.estimated_distance_km,
    fd.total_fare,
    p.payment_method,
    p.payment_status,
    rt.score AS customer_rating,
    r.completed_at
FROM rides r
JOIN customers c ON r.customer_id = c.customer_id
JOIN ride_categories rc ON r.category_id = rc.category_id
JOIN driver_assignments da ON r.ride_id = da.ride_id AND da.assignment_status = 'Completed'
JOIN drivers d ON da.driver_id = d.driver_id
JOIN fare_details fd ON r.ride_id = fd.ride_id
LEFT JOIN payments p ON r.ride_id = p.ride_id AND p.payment_status = 'Success'
LEFT JOIN ratings rt ON r.ride_id = rt.ride_id
WHERE r.status = 'Completed';

-- 6. Payment History
CREATE OR REPLACE VIEW vw_payment_history AS
SELECT
    p.payment_id,
    p.ride_id,
    c.full_name AS customer_name,
    p.amount,
    p.payment_method,
    p.payment_status,
    p.paid_at,
    COUNT(pt.transaction_id) AS total_attempts
FROM payments p
JOIN customers c ON p.customer_id = c.customer_id
LEFT JOIN payment_transactions pt ON p.payment_id = pt.payment_id
GROUP BY p.payment_id, p.ride_id, c.full_name, p.amount, p.payment_method, p.payment_status, p.paid_at
ORDER BY p.paid_at DESC;

-- 7. Admin Dashboard (Single-Row Live KPIs)
CREATE OR REPLACE VIEW vw_admin_dashboard AS
SELECT
    (SELECT COUNT(*) FROM customers WHERE account_status = 'Active') AS total_active_customers,
    (SELECT COUNT(*) FROM drivers WHERE account_status = 'Active') AS total_active_drivers,
    (SELECT COUNT(*) FROM drivers WHERE availability_status = 'Available') AS available_drivers,
    (SELECT COUNT(*) FROM rides) AS total_bookings,
    (SELECT COUNT(*) FROM rides WHERE status IN ('Requested', 'Assigned', 'Accepted', 'Ongoing')) AS active_rides,
    (SELECT COUNT(*) FROM rides WHERE status = 'Completed') AS completed_rides,
    (SELECT COUNT(*) FROM rides WHERE status = 'Cancelled') AS cancelled_rides,
    (SELECT COALESCE(SUM(amount), 0.00) FROM payments WHERE payment_status = 'Success') AS total_revenue_collected,
    (SELECT COUNT(*) FROM complaints WHERE resolution_status IN ('Open', 'InProgress')) AS open_complaints;

-- 8. Revenue Summary by Category & Payment Method
CREATE OR REPLACE VIEW vw_revenue_summary AS
SELECT
    rc.category_name,
    COALESCE(p.payment_method, 'Unpaid') AS payment_method,
    COUNT(r.ride_id) AS total_rides,
    COALESCE(SUM(fd.total_fare), 0.00) AS gross_fare,
    COALESCE(SUM(CASE WHEN p.payment_status = 'Success' THEN p.amount ELSE 0 END), 0.00) AS collected_revenue,
    ROUND(COALESCE(AVG(fd.total_fare), 0.00), 2) AS avg_fare
FROM rides r
JOIN ride_categories rc ON r.category_id = rc.category_id
LEFT JOIN fare_details fd ON r.ride_id = fd.ride_id
LEFT JOIN payments p ON r.ride_id = p.ride_id AND p.payment_status = 'Success'
WHERE r.status = 'Completed'
GROUP BY rc.category_name, p.payment_method
ORDER BY rc.category_name, collected_revenue DESC;
