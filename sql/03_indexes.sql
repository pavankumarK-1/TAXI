-- ============================================================================
-- FILE: 03_indexes.sql
-- PURPOSE: Performance indexes + Partial Unique Indexes enforcing critical
--          concurrency and business integrity rules at the storage level.
-- ============================================================================

-- 1. Performance Indexes for Foreign Keys & Frequent Lookups
CREATE INDEX idx_rides_customer_id   ON rides(customer_id);
CREATE INDEX idx_rides_status        ON rides(status);
CREATE INDEX idx_rides_requested_at  ON rides(requested_at DESC);

CREATE INDEX idx_assign_ride_id      ON driver_assignments(ride_id);
CREATE INDEX idx_assign_driver_id    ON driver_assignments(driver_id);

CREATE INDEX idx_history_ride_id     ON ride_status_history(ride_id, changed_at);
CREATE INDEX idx_payments_ride_id    ON payments(ride_id);
CREATE INDEX idx_payments_cust_id    ON payments(customer_id);
CREATE INDEX idx_driver_loc_driver   ON driver_locations(driver_id, updated_at DESC);
CREATE INDEX idx_login_user          ON login_history(user_role, user_id, login_time DESC);

-- 2. Partial Unique Index: Prevent a driver from having TWO overlapping active assignments
--    (Pending or Accepted) at the same time!
CREATE UNIQUE INDEX uq_active_driver_assignment
    ON driver_assignments(driver_id)
    WHERE assignment_status IN ('Pending', 'Accepted');

-- 3. Partial Unique Index: Prevent duplicate SUCCESSFUL payments for the same ride!
CREATE UNIQUE INDEX uq_one_successful_payment_per_ride
    ON payments(ride_id)
    WHERE payment_status = 'Success';
