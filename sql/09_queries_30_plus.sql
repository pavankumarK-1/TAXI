-- ============================================================================
-- FILE: 09_queries_30_plus.sql
-- PURPOSE: 32 meaningful SQL queries demonstrating SELECT, WHERE, ORDER BY,
--          GROUP BY, HAVING, DISTINCT, Aggregates, all JOIN types, Subqueries,
--          EXISTS, IN, BETWEEN, DML (INSERT/UPDATE/DELETE), Views, & Transactions.
-- EXECUTE ON: taxibookingdb
-- ============================================================================

-- Q1. SELECT + WHERE + ORDER BY: List all Available drivers ordered by highest rating
SELECT driver_id, full_name, phone_number, avg_rating, total_trips
FROM drivers
WHERE availability_status = 'Available' AND account_status = 'Active'
ORDER BY avg_rating DESC, total_trips DESC;

-- Q2. DISTINCT: List unique pickup locations across all rides
SELECT DISTINCT pickup_location
FROM rides
ORDER BY pickup_location;

-- Q3. BETWEEN: Find rides with estimated distance between 5 km and 15 km
SELECT ride_id, pickup_location, drop_location, estimated_distance_km, estimated_fare, status
FROM rides
WHERE estimated_distance_km BETWEEN 5.00 AND 15.00
ORDER BY estimated_distance_km;

-- Q4. IN: Find all payments made via UPI or Card that succeeded
SELECT payment_id, ride_id, customer_id, amount, payment_method, paid_at
FROM payments
WHERE payment_method IN ('UPI', 'Card') AND payment_status = 'Success';

-- Q5. COUNT + GROUP BY: Count rides by current status
SELECT status, COUNT(*) AS ride_count
FROM rides
GROUP BY status
ORDER BY ride_count DESC;

-- Q6. SUM + AVG + MAX + MIN: Fare statistics across completed rides
SELECT
    COUNT(*) AS completed_rides,
    SUM(total_fare) AS total_revenue,
    ROUND(AVG(total_fare), 2) AS avg_fare,
    MIN(total_fare) AS min_fare,
    MAX(total_fare) AS max_fare
FROM fare_details;

-- Q7. GROUP BY + HAVING: Customers who have booked more than 1 ride
SELECT c.customer_id, c.full_name, COUNT(r.ride_id) AS total_bookings
FROM customers c
JOIN rides r ON c.customer_id = r.customer_id
GROUP BY c.customer_id, c.full_name
HAVING COUNT(r.ride_id) > 1
ORDER BY total_bookings DESC;

-- Q8. GROUP BY + HAVING: Payment methods with total successful collection > ₹500
SELECT payment_method, COUNT(*) AS txn_count, SUM(amount) AS total_collected
FROM payments
WHERE payment_status = 'Success'
GROUP BY payment_method
HAVING SUM(amount) > 500.00
ORDER BY total_collected DESC;

-- Q9. INNER JOIN: List all vehicles with their driver name and ride category
SELECT v.vehicle_id, v.registration_number, v.model_name, rc.category_name, d.full_name AS driver_name, d.availability_status
FROM vehicles v
INNER JOIN drivers d ON v.driver_id = d.driver_id
INNER JOIN ride_categories rc ON v.category_id = rc.category_id
ORDER BY rc.category_name, d.full_name;

-- Q10. LEFT JOIN: List all customers and their total spending (including 0 if no paid rides)
SELECT c.customer_id, c.full_name, COALESCE(SUM(p.amount), 0.00) AS total_spent
FROM customers c
LEFT JOIN payments p ON c.customer_id = p.customer_id AND p.payment_status = 'Success'
GROUP BY c.customer_id, c.full_name
ORDER BY total_spent DESC;

-- Q11. RIGHT JOIN: Show all ride categories and any currently Requested rides in them
SELECT r.ride_id, r.pickup_location, rc.category_name, rc.base_fare
FROM rides r
RIGHT JOIN ride_categories rc ON r.category_id = rc.category_id AND r.status = 'Requested'
ORDER BY rc.category_name;

-- Q12. FULL OUTER JOIN: Compare all drivers and their latest complaint records (if any)
SELECT d.driver_id, d.full_name AS driver_name, cp.complaint_id, cp.category, cp.resolution_status
FROM drivers d
FULL OUTER JOIN complaints cp ON d.driver_id = cp.driver_id
ORDER BY d.driver_id NULLS LAST;

-- Q13. SELF JOIN: Find pairs of drivers operating in the same city area (Tumakuru vs Bengaluru)
SELECT
    d1.driver_id AS driver1_id, d1.full_name AS driver1_name,
    d2.driver_id AS driver2_id, d2.full_name AS driver2_name,
    CASE WHEN dl1.current_area LIKE '%Tumakuru%' THEN 'Tumakuru' ELSE 'Bengaluru' END AS city
FROM driver_locations dl1
JOIN driver_locations dl2
    ON dl1.driver_id < dl2.driver_id
    AND (
        (dl1.current_area LIKE '%Tumakuru%' AND dl2.current_area LIKE '%Tumakuru%') OR
        (dl1.current_area LIKE '%Bengaluru%' AND dl2.current_area LIKE '%Bengaluru%')
    )
JOIN drivers d1 ON dl1.driver_id = d1.driver_id
JOIN drivers d2 ON dl2.driver_id = d2.driver_id
ORDER BY city, d1.driver_id;

-- Q14. Non-correlated Subquery: Find rides whose final fare is above the overall average fare
SELECT r.ride_id, r.pickup_location, r.drop_location, fd.total_fare
FROM rides r
JOIN fare_details fd ON r.ride_id = fd.ride_id
WHERE fd.total_fare > (SELECT AVG(total_fare) FROM fare_details)
ORDER BY fd.total_fare DESC;

-- Q15. Correlated Subquery: For each customer, find their most expensive completed ride
SELECT c.customer_id, c.full_name, r.ride_id, fd.total_fare
FROM customers c
JOIN rides r ON c.customer_id = r.customer_id
JOIN fare_details fd ON r.ride_id = fd.ride_id
WHERE fd.total_fare = (
    SELECT MAX(fd2.total_fare)
    FROM rides r2
    JOIN fare_details fd2 ON r2.ride_id = fd2.ride_id
    WHERE r2.customer_id = c.customer_id
);

-- Q16. EXISTS: Find customers who have at least one Failed payment attempt
SELECT c.customer_id, c.full_name, c.phone_number
FROM customers c
WHERE EXISTS (
    SELECT 1 FROM payments p
    WHERE p.customer_id = c.customer_id AND p.payment_status = 'Failed'
);

-- Q17. NOT EXISTS: Find drivers who have zero complaints filed against them
SELECT d.driver_id, d.full_name, d.avg_rating
FROM drivers d
WHERE NOT EXISTS (
    SELECT 1 FROM complaints cp WHERE cp.driver_id = d.driver_id
)
ORDER BY d.driver_id;

-- Q18. Multi-table JOIN + Audit: Full status transition timeline for Ride 1
SELECT rsh.history_id, r.ride_id, rsh.old_status, rsh.new_status, rsh.changed_by, rsh.changed_at
FROM ride_status_history rsh
JOIN rides r ON rsh.ride_id = r.ride_id
WHERE r.ride_id = 1
ORDER BY rsh.changed_at;

-- Q19. Function Call: Estimate fare for a 12.5 km, 28 min SUV ride with 1.2x surge
SELECT fn_estimate_fare(3, 12.50, 28, 1.20) AS estimated_suv_surge_fare;

-- Q20. Function Call: Calculate net earnings for Driver 1 (Manjunath Gowda)
SELECT * FROM fn_calculate_driver_earnings(1);

-- Q21. View Query: Inspect Admin Dashboard KPIs
SELECT * FROM vw_admin_dashboard;

-- Q22. View Query: Inspect Revenue Summary by category and payment method
SELECT * FROM vw_revenue_summary;

-- Q23. View Query: Inspect Active Rides
SELECT * FROM vw_active_rides;

-- Q24. View Query: Inspect Payment History with retry counts
SELECT * FROM vw_payment_history;

-- Q25. Cancellation Analysis: Total cancellation fees collected by cancelled_by
SELECT cancelled_by, COUNT(*) AS cancel_count, SUM(cancellation_fee) AS total_fees
FROM cancellations
GROUP BY cancelled_by;

-- Q26. Driver Performance Ranking (Window Function): Rank drivers by net earnings
SELECT
    d.driver_id,
    d.full_name,
    d.avg_rating,
    COUNT(DISTINCT da.ride_id) AS completed_rides,
    COALESCE(SUM(fd.total_fare), 0.00) AS gross_revenue,
    RANK() OVER (ORDER BY COALESCE(SUM(fd.total_fare), 0.00) DESC) AS revenue_rank
FROM drivers d
LEFT JOIN driver_assignments da ON d.driver_id = da.driver_id AND da.assignment_status = 'Completed'
LEFT JOIN fare_details fd ON da.ride_id = fd.ride_id
GROUP BY d.driver_id, d.full_name, d.avg_rating;

-- Q27. Completed Rides with Pending/Failed Payment (Unpaid Completed Rides)
SELECT r.ride_id, c.full_name AS customer_name, fd.total_fare, p.payment_status
FROM rides r
JOIN customers c ON r.customer_id = c.customer_id
JOIN fare_details fd ON r.ride_id = fd.ride_id
LEFT JOIN payments p ON r.ride_id = p.ride_id AND p.payment_status = 'Success'
WHERE r.status = 'Completed' AND p.payment_id IS NULL;

-- Q28. INSERT: Register a new customer and log their first login
INSERT INTO customers (full_name, email, phone_number, password_hash, home_address)
VALUES ('Siddharth Menon', 'siddharth.m@gmail.com', '9845011199', 'hash_sid_99', 'BTM Layout, Bengaluru')
RETURNING customer_id, full_name, created_at;

-- Q29. UPDATE: Resolve an open complaint and record resolution timestamp
UPDATE complaints
SET resolution_status = 'Resolved',
    resolved_at = CURRENT_TIMESTAMP
WHERE complaint_id = 1
RETURNING complaint_id, category, resolution_status, resolved_at;

-- Q30. UPDATE: Driver updates their live GPS location
UPDATE driver_locations
SET current_area = 'Majestic Bus Stand, Bengaluru',
    latitude = 12.976700,
    longitude = 77.571300,
    updated_at = CURRENT_TIMESTAMP
WHERE driver_id = 3
RETURNING *;

-- Q31. DELETE (Safe cleanup inside a transaction): Remove a test login_history entry
BEGIN;
    DELETE FROM login_history
    WHERE login_id = (SELECT MAX(login_id) FROM login_history)
    RETURNING *;
ROLLBACK; -- Rolled back so sample data stays intact; use COMMIT to persist!

-- Q32. Transaction with SAVEPOINT: Cancel Requested Ride 18 safely
BEGIN;
    CALL sp_cancel_booking(18, 'Customer', 'Driver taking too long');
    SELECT ride_id, status FROM rides WHERE ride_id = 18;
    SELECT * FROM cancellations WHERE ride_id = 18;
ROLLBACK; -- Change to COMMIT during live demo to persist cancellation!
