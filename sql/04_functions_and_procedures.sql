-- ============================================================================
-- FILE: 04_functions_and_procedures.sql
-- PURPOSE: Stored functions and procedures for core taxi booking operations.
-- EXECUTE ON: taxibookingdb
-- ============================================================================

-- 1. FUNCTION: Estimate Fare
CREATE OR REPLACE FUNCTION fn_estimate_fare(
    p_category_id   INTEGER,
    p_distance_km   NUMERIC,
    p_duration_min  INTEGER DEFAULT 15,
    p_surge         NUMERIC DEFAULT 1.00
)
RETURNS NUMERIC(10,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_cat       ride_categories%ROWTYPE;
    v_raw_fare  NUMERIC(10,2);
BEGIN
    SELECT * INTO v_cat
    FROM ride_categories
    WHERE category_id = p_category_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid category_id: %', p_category_id;
    END IF;

    v_raw_fare := ROUND(
        (v_cat.base_fare + (p_distance_km * v_cat.per_km_rate) + (p_duration_min * v_cat.per_min_rate)) * p_surge,
        2
    );

    RETURN GREATEST(v_cat.minimum_fare, v_raw_fare);
END;
$$;

-- 2. FUNCTION: Calculate Driver Earnings (80% driver share, 20% platform fee)
CREATE OR REPLACE FUNCTION fn_calculate_driver_earnings(p_driver_id INTEGER)
RETURNS TABLE (
    driver_id           INTEGER,
    driver_name         VARCHAR,
    completed_rides     BIGINT,
    gross_fare_total    NUMERIC(12,2),
    platform_fee_20pct  NUMERIC(12,2),
    net_driver_earnings NUMERIC(12,2)
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        d.driver_id,
        d.full_name,
        COUNT(DISTINCT r.ride_id) AS completed_rides,
        COALESCE(SUM(fd.total_fare), 0.00)::NUMERIC(12,2) AS gross_fare_total,
        ROUND(COALESCE(SUM(fd.total_fare), 0.00) * 0.20, 2)::NUMERIC(12,2) AS platform_fee_20pct,
        ROUND(COALESCE(SUM(fd.total_fare), 0.00) * 0.80, 2)::NUMERIC(12,2) AS net_driver_earnings
    FROM drivers d
    LEFT JOIN driver_assignments da
        ON d.driver_id = da.driver_id AND da.assignment_status = 'Completed'
    LEFT JOIN rides r
        ON da.ride_id = r.ride_id AND r.status = 'Completed'
    LEFT JOIN fare_details fd
        ON r.ride_id = fd.ride_id
    WHERE d.driver_id = p_driver_id
    GROUP BY d.driver_id, d.full_name;
END;
$$;

-- 3. PROCEDURE: Create Booking
CREATE OR REPLACE PROCEDURE sp_create_booking(
    IN  p_customer_id   INTEGER,
    IN  p_category_id   INTEGER,
    IN  p_pickup        VARCHAR,
    IN  p_drop          VARCHAR,
    IN  p_distance_km   NUMERIC,
    IN  p_duration_min  INTEGER,
    OUT p_ride_id       INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_cust_status VARCHAR(20);
    v_est_fare    NUMERIC(10,2);
BEGIN
    SELECT account_status INTO v_cust_status
    FROM customers
    WHERE customer_id = p_customer_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Customer % does not exist.', p_customer_id;
    END IF;

    IF v_cust_status <> 'Active' THEN
        RAISE EXCEPTION 'Customer % is % and cannot book rides.', p_customer_id, v_cust_status;
    END IF;

    v_est_fare := fn_estimate_fare(p_category_id, p_distance_km, p_duration_min, 1.00);

    INSERT INTO rides (
        customer_id, category_id, pickup_location, drop_location,
        estimated_distance_km, estimated_duration_min, estimated_fare, status
    )
    VALUES (
        p_customer_id, p_category_id, p_pickup, p_drop,
        p_distance_km, p_duration_min, v_est_fare, 'Requested'
    )
    RETURNING ride_id INTO p_ride_id;
END;
$$;

-- 4. PROCEDURE: Assign Driver (Uses FOR UPDATE row locking for concurrency safety)
CREATE OR REPLACE PROCEDURE sp_assign_driver(
    IN p_ride_id   INTEGER,
    IN p_driver_id INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_ride_status   VARCHAR(20);
    v_ride_cat      INTEGER;
    v_drv_avail     VARCHAR(20);
    v_drv_status    VARCHAR(20);
    v_vehicle_id    INTEGER;
    v_veh_cat       INTEGER;
BEGIN
    -- Lock the ride row
    SELECT status, category_id INTO v_ride_status, v_ride_cat
    FROM rides
    WHERE ride_id = p_ride_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Ride % not found.', p_ride_id;
    END IF;

    IF v_ride_status <> 'Requested' THEN
        RAISE EXCEPTION 'Ride % is in status %, expected Requested.', p_ride_id, v_ride_status;
    END IF;

    -- Lock the driver row to prevent double-booking by concurrent transactions
    SELECT availability_status, account_status INTO v_drv_avail, v_drv_status
    FROM drivers
    WHERE driver_id = p_driver_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Driver % not found.', p_driver_id;
    END IF;

    IF v_drv_status <> 'Active' OR v_drv_avail <> 'Available' THEN
        RAISE EXCEPTION 'Driver % is not available (status: %, availability: %).', p_driver_id, v_drv_status, v_drv_avail;
    END IF;

    SELECT vehicle_id, category_id INTO v_vehicle_id, v_veh_cat
    FROM vehicles
    WHERE driver_id = p_driver_id AND is_active = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Driver % has no active vehicle.', p_driver_id;
    END IF;

    IF v_veh_cat <> v_ride_cat THEN
        RAISE EXCEPTION 'Vehicle category (%) does not match ride category (%).', v_veh_cat, v_ride_cat;
    END IF;

    INSERT INTO driver_assignments (ride_id, driver_id, vehicle_id, assignment_status)
    VALUES (p_ride_id, p_driver_id, v_vehicle_id, 'Pending');

    UPDATE rides
    SET status = 'Assigned'
    WHERE ride_id = p_ride_id;

    UPDATE drivers
    SET availability_status = 'Busy'
    WHERE driver_id = p_driver_id;
END;
$$;

-- 5. PROCEDURE: Driver Accept or Reject Assignment
CREATE OR REPLACE PROCEDURE sp_driver_respond(
    IN p_ride_id   INTEGER,
    IN p_driver_id INTEGER,
    IN p_accept    BOOLEAN
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_assign_id INTEGER;
BEGIN
    SELECT assignment_id INTO v_assign_id
    FROM driver_assignments
    WHERE ride_id = p_ride_id
      AND driver_id = p_driver_id
      AND assignment_status = 'Pending'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No pending assignment found for ride % and driver %.', p_ride_id, p_driver_id;
    END IF;

    IF p_accept THEN
        UPDATE driver_assignments
        SET assignment_status = 'Accepted', responded_at = CURRENT_TIMESTAMP
        WHERE assignment_id = v_assign_id;

        UPDATE rides
        SET status = 'Accepted'
        WHERE ride_id = p_ride_id;
    ELSE
        UPDATE driver_assignments
        SET assignment_status = 'Rejected', responded_at = CURRENT_TIMESTAMP
        WHERE assignment_id = v_assign_id;

        UPDATE rides
        SET status = 'Requested'
        WHERE ride_id = p_ride_id;

        UPDATE drivers
        SET availability_status = 'Available'
        WHERE driver_id = p_driver_id;
    END IF;
END;
$$;

-- 6. PROCEDURE: Start Ride
CREATE OR REPLACE PROCEDURE sp_start_ride(
    IN p_ride_id   INTEGER,
    IN p_driver_id INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_ride_status VARCHAR(20);
BEGIN
    SELECT r.status INTO v_ride_status
    FROM rides r
    JOIN driver_assignments da ON da.ride_id = r.ride_id
    WHERE r.ride_id = p_ride_id
      AND da.driver_id = p_driver_id
      AND da.assignment_status = 'Accepted'
    FOR UPDATE OF r;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Accepted ride % not found for driver %.', p_ride_id, p_driver_id;
    END IF;

    IF v_ride_status <> 'Accepted' THEN
        RAISE EXCEPTION 'Ride % must be Accepted before starting (current: %).', p_ride_id, v_ride_status;
    END IF;

    UPDATE rides
    SET status = 'Ongoing',
        started_at = CURRENT_TIMESTAMP
    WHERE ride_id = p_ride_id;
END;
$$;

-- 7. PROCEDURE: Complete Ride & Finalize Fare
CREATE OR REPLACE PROCEDURE sp_complete_ride(
    IN p_ride_id            INTEGER,
    IN p_driver_id          INTEGER,
    IN p_actual_distance_km NUMERIC DEFAULT NULL,
    IN p_surge              NUMERIC DEFAULT 1.00,
    IN p_discount           NUMERIC DEFAULT 0.00
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_ride        rides%ROWTYPE;
    v_cat         ride_categories%ROWTYPE;
    v_assign_id   INTEGER;
    v_dist        NUMERIC(6,2);
    v_dist_fare   NUMERIC(8,2);
    v_time_fare   NUMERIC(8,2);
    v_subtotal    NUMERIC(10,2);
    v_tax         NUMERIC(8,2);
    v_total       NUMERIC(10,2);
BEGIN
    SELECT r.* INTO v_ride
    FROM rides r
    WHERE r.ride_id = p_ride_id
    FOR UPDATE;

    IF NOT FOUND OR v_ride.status <> 'Ongoing' THEN
        RAISE EXCEPTION 'Ride % is not Ongoing (status: %).', p_ride_id, COALESCE(v_ride.status, 'NOT FOUND');
    END IF;

    SELECT assignment_id INTO v_assign_id
    FROM driver_assignments
    WHERE ride_id = p_ride_id AND driver_id = p_driver_id AND assignment_status = 'Accepted'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Driver % is not assigned to ongoing ride %.', p_driver_id, p_ride_id;
    END IF;

    SELECT * INTO v_cat FROM ride_categories WHERE category_id = v_ride.category_id;

    v_dist := COALESCE(p_actual_distance_km, v_ride.estimated_distance_km);
    v_dist_fare := ROUND(v_dist * v_cat.per_km_rate, 2);
    v_time_fare := ROUND(v_ride.estimated_duration_min * v_cat.per_min_rate, 2);
    v_subtotal  := GREATEST(v_cat.minimum_fare, ROUND((v_cat.base_fare + v_dist_fare + v_time_fare) * p_surge, 2));
    v_tax       := ROUND(v_subtotal * 0.05, 2); -- 5% GST
    v_total     := GREATEST(0.00, ROUND(v_subtotal + v_tax - p_discount, 2));

    UPDATE rides
    SET status = 'Completed',
        completed_at = CURRENT_TIMESTAMP
    WHERE ride_id = p_ride_id;

    UPDATE driver_assignments
    SET assignment_status = 'Completed'
    WHERE assignment_id = v_assign_id;

    INSERT INTO fare_details (
        ride_id, base_fare, distance_fare, time_fare,
        surge_multiplier, tax_amount, discount_amount, total_fare
    )
    VALUES (
        p_ride_id, v_cat.base_fare, v_dist_fare, v_time_fare,
        p_surge, v_tax, p_discount, v_total
    );

    UPDATE drivers
    SET availability_status = 'Available',
        total_trips = total_trips + 1
    WHERE driver_id = p_driver_id;
END;
$$;

-- 8. PROCEDURE: Process Payment (Prevents duplicate success payments)
CREATE OR REPLACE PROCEDURE sp_process_payment(
    IN p_ride_id        INTEGER,
    IN p_customer_id    INTEGER,
    IN p_payment_method VARCHAR,
    IN p_simulate_fail  BOOLEAN DEFAULT FALSE,
    IN p_gateway_ref    VARCHAR DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_ride_status VARCHAR(20);
    v_ride_cust   INTEGER;
    v_total_fare  NUMERIC(10,2);
    v_payment_id  INTEGER;
    v_ref         VARCHAR(60);
BEGIN
    SELECT status, customer_id INTO v_ride_status, v_ride_cust
    FROM rides
    WHERE ride_id = p_ride_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Ride % not found.', p_ride_id;
    END IF;

    IF v_ride_cust <> p_customer_id THEN
        RAISE EXCEPTION 'Customer % is not the owner of ride %.', p_customer_id, p_ride_id;
    END IF;

    IF v_ride_status <> 'Completed' THEN
        RAISE EXCEPTION 'Payment allowed only for Completed rides (current: %).', v_ride_status;
    END IF;

    IF EXISTS (SELECT 1 FROM payments WHERE ride_id = p_ride_id AND payment_status = 'Success') THEN
        RAISE EXCEPTION 'Ride % is already paid.', p_ride_id;
    END IF;

    SELECT total_fare INTO v_total_fare
    FROM fare_details
    WHERE ride_id = p_ride_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Fare not finalized for ride %.', p_ride_id;
    END IF;

    v_ref := COALESCE(p_gateway_ref, 'TXN-' || p_ride_id || '-' || EXTRACT(EPOCH FROM CURRENT_TIMESTAMP)::BIGINT);

    INSERT INTO payments (ride_id, customer_id, amount, payment_method, payment_status)
    VALUES (p_ride_id, p_customer_id, v_total_fare, p_payment_method, 'Initiated')
    RETURNING payment_id INTO v_payment_id;

    IF p_simulate_fail THEN
        UPDATE payments
        SET payment_status = 'Failed'
        WHERE payment_id = v_payment_id;

        UPDATE payment_transactions
        SET failure_reason = 'Gateway declined / Insufficient balance'
        WHERE payment_id = v_payment_id AND attempt_status = 'Failed';
    ELSE
        UPDATE payments
        SET payment_status = 'Success',
            paid_at = CURRENT_TIMESTAMP
        WHERE payment_id = v_payment_id;
    END IF;
END;
$$;

-- 9. PROCEDURE: Cancel Booking
CREATE OR REPLACE PROCEDURE sp_cancel_booking(
    IN p_ride_id      INTEGER,
    IN p_cancelled_by VARCHAR,
    IN p_reason       TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status    VARCHAR(20);
    v_driver_id INTEGER;
    v_fee       NUMERIC(8,2) := 0.00;
BEGIN
    SELECT status INTO v_status
    FROM rides
    WHERE ride_id = p_ride_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Ride % not found.', p_ride_id;
    END IF;

    IF v_status IN ('Ongoing', 'Completed', 'Cancelled') THEN
        RAISE EXCEPTION 'Cannot cancel ride % in status %.', p_ride_id, v_status;
    END IF;

    IF p_cancelled_by = 'Customer' AND v_status IN ('Assigned', 'Accepted') THEN
        v_fee := 50.00;
    END IF;

    SELECT driver_id INTO v_driver_id
    FROM driver_assignments
    WHERE ride_id = p_ride_id AND assignment_status IN ('Pending', 'Accepted')
    FOR UPDATE;

    IF FOUND THEN
        UPDATE driver_assignments
        SET assignment_status = 'Cancelled', responded_at = CURRENT_TIMESTAMP
        WHERE ride_id = p_ride_id AND assignment_status IN ('Pending', 'Accepted');

        UPDATE drivers
        SET availability_status = 'Available'
        WHERE driver_id = v_driver_id;
    END IF;

    UPDATE rides
    SET status = 'Cancelled'
    WHERE ride_id = p_ride_id;

    INSERT INTO cancellations (ride_id, cancelled_by, reason, cancellation_fee)
    VALUES (p_ride_id, p_cancelled_by, p_reason, v_fee);
END;
$$;
