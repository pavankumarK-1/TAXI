-- ============================================================================
-- FILE: 08_transactions_and_acid_demos.sql
-- PURPOSE: Executable PostgreSQL transaction workflows and ACID demonstrations.
--          Run each block step-by-step in pgAdmin 4 Query Tool!
-- EXECUTE ON: taxibookingdb
-- ============================================================================

-- ============================================================================
-- PART A: COMPLETE END-TO-END TAXI BOOKING WORKFLOW (ATOMIC TRANSACTIONS)
-- Workflow: Book Taxi -> Assign Driver -> Driver Accept -> Start Ride ->
--           Complete Ride -> Payment (with Savepoint) -> Rating
-- ============================================================================

-- STEP 1: Customer 2 books a Mini taxi (Ride ID will be 23 if fresh)
BEGIN;
    CALL sp_create_booking(
        2,                                  -- Customer: Ananya Rao
        1,                                  -- Category: Mini
        'SS Puram, Tumakuru',               -- Pickup
        'Tumakuru Railway Station',         -- Drop
        6.00,                               -- Distance km
        18,                                 -- Duration min
        NULL                                -- OUT p_ride_id
    );
COMMIT;

-- Verify created ride & auto-logged status history
SELECT * FROM rides ORDER BY ride_id DESC LIMIT 1;
SELECT * FROM ride_status_history ORDER BY history_id DESC LIMIT 2;

-- STEP 2: Atomic Driver Assignment (Assign Driver 1 to the newly created Ride 23)
-- Check BEFORE state:
SELECT driver_id, full_name, availability_status FROM drivers WHERE driver_id = 1;
SELECT ride_id, status FROM rides WHERE ride_id = 23;

BEGIN;
    CALL sp_assign_driver(23, 1);
COMMIT;

-- Check AFTER state:
SELECT driver_id, full_name, availability_status FROM drivers WHERE driver_id = 1; -- Now 'Busy'
SELECT ride_id, status FROM rides WHERE ride_id = 23;                             -- Now 'Assigned'
SELECT * FROM driver_assignments WHERE ride_id = 23;
SELECT * FROM ride_status_history WHERE ride_id = 23 ORDER BY changed_at;

-- STEP 3: Driver Accepts, Starts, and Completes the Ride
BEGIN;
    CALL sp_driver_respond(23, 1, TRUE);
COMMIT;

BEGIN;
    CALL sp_start_ride(23, 1);
COMMIT;

BEGIN;
    CALL sp_complete_ride(23, 1, 6.40, 1.00, 10.00);
COMMIT;

-- Verify Ride, Driver Availability, Fare Details, and Status History
SELECT ride_id, status, started_at, completed_at FROM rides WHERE ride_id = 23;
SELECT driver_id, availability_status, total_trips FROM drivers WHERE driver_id = 1; -- Back to 'Available'
SELECT * FROM fare_details WHERE ride_id = 23;
SELECT * FROM ride_status_history WHERE ride_id = 23 ORDER BY history_id;

-- STEP 4: Payment with SAVEPOINT (Simulate failed UPI attempt, rollback to savepoint, then pay via Cash)
BEGIN;
    -- Attempt 1: Failed UPI (we log it or test rollback with savepoint)
    SAVEPOINT sp_before_payment;
    CALL sp_process_payment(23, 2, 'UPI', TRUE);
    -- Suppose app decides to roll back the failed attempt and retry with Cash:
    ROLLBACK TO SAVEPOINT sp_before_payment;

    -- Attempt 2: Successful Cash payment
    CALL sp_process_payment(23, 2, 'Cash', FALSE);
    RELEASE SAVEPOINT sp_before_payment;
COMMIT;

SELECT * FROM payments WHERE ride_id = 23;
SELECT pt.* FROM payment_transactions pt
JOIN payments p ON pt.payment_id = p.payment_id
WHERE p.ride_id = 23;

-- STEP 5: Customer Rates Driver (Trigger auto-recalculates avg_rating)
BEGIN;
    INSERT INTO ratings (ride_id, customer_id, driver_id, score, feedback)
    VALUES (23, 2, 1, 5, 'Clean cab and smooth ride to station');
COMMIT;

SELECT driver_id, full_name, avg_rating FROM drivers WHERE driver_id = 1;


-- ============================================================================
-- PART B: ACID PROPERTIES DEMONSTRATIONS
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. ATOMICITY DEMO:
--    Booking + Driver Assignment: if driver assignment fails (e.g., Driver 10
--    is 'Offline'), ROLLBACK ensures the ride is NOT left orphaned!
-- ----------------------------------------------------------------------------
-- Count rides before:
SELECT COUNT(*) AS rides_before FROM rides;

BEGIN;
    INSERT INTO rides (customer_id, category_id, pickup_location, drop_location, estimated_distance_km, estimated_duration_min, estimated_fare, status)
    VALUES (1, 3, 'SIT Campus, Tumakuru', 'Bengaluru Airport', 85.00, 110, 2235.00, 'Requested');

    -- Now try assigning Driver 10 who is 'Offline' -> raises exception -> ROLLBACK!
    -- (In pgAdmin 4, run these statements; the error aborts the transaction block)
    CALL sp_assign_driver((SELECT MAX(ride_id) FROM rides), 10);
ROLLBACK;

-- Count rides after ROLLBACK: identical to rides_before!
SELECT COUNT(*) AS rides_after FROM rides;


-- ----------------------------------------------------------------------------
-- 2. CONSISTENCY DEMO:
--    CHECK constraints, triggers, and partial unique indexes reject invalid data.
--    (Run each statement individually to observe the PostgreSQL error)
-- ----------------------------------------------------------------------------
-- (a) Invalid rating score (6 is outside 1..5):
-- INSERT INTO ratings (ride_id, customer_id, driver_id, score) VALUES (12, 3, 1, 6);
-- ERROR: new row for relation "ratings" violates check constraint "chk_rating_score"

-- (b) Completed ride cannot be cancelled (Trigger + Procedure guard):
-- CALL sp_cancel_booking(1, 'Customer', 'Trying to cancel completed ride');
-- ERROR: Cannot cancel ride 1 in status Completed.

-- (c) Duplicate successful payment prevented by Partial Unique Index:
-- INSERT INTO payments (ride_id, customer_id, amount, payment_method, payment_status)
-- VALUES (1, 1, 134.93, 'UPI', 'Success');
-- ERROR: duplicate key value violates unique constraint "uq_one_successful_payment_per_ride"


-- ----------------------------------------------------------------------------
-- 3. ISOLATION DEMO (Concurrency Control with FOR UPDATE):
--    Open TWO Query Tool tabs in pgAdmin 4 (Session A and Session B) to test
--    that two customers cannot assign the same Available driver (e.g. Driver 2)
--    to two different Requested rides (Ride 16 and Ride 18) simultaneously.
-- ----------------------------------------------------------------------------
-- [SESSION A]:
-- BEGIN;
-- CALL sp_assign_driver(16, 2);
-- (Do NOT COMMIT yet! Driver 2 row is now locked by Session A)

-- [SESSION B] (Run while Session A is uncommitted):
-- BEGIN;
-- CALL sp_assign_driver(18, 2);
-- (Session B BLOCKS waiting for Session A's lock!)

-- [SESSION A]:
-- COMMIT;
-- (Now Session B unblocks, re-reads Driver 2's availability_status = 'Busy',
--  and FAILS with: "Driver 2 is not available (status: Active, availability: Busy)")

-- [SESSION B]:
-- ROLLBACK;


-- ----------------------------------------------------------------------------
-- 4. DURABILITY DEMO:
--    Committed transactions are persisted in PostgreSQL WAL & data files.
--    Even after disconnecting/restarting PostgreSQL, Ride 23 and its payment
--    remain permanently stored:
-- ----------------------------------------------------------------------------
SELECT * FROM vw_complete_booking_details WHERE ride_id = 23;
