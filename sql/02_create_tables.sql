-- ============================================================================
-- FILE: 02_create_tables.sql
-- PURPOSE: Create all 16 normalized (3NF) tables with PK, FK, UNIQUE,
--          NOT NULL, CHECK, and DEFAULT constraints in taxibookingdb.
-- EXECUTE ON: taxibookingdb (via pgAdmin 4 Query Tool)
-- ============================================================================

-- Clean slate (safe re-run order if resetting)
DROP TABLE IF EXISTS login_history CASCADE;
DROP TABLE IF EXISTS complaints CASCADE;
DROP TABLE IF EXISTS driver_locations CASCADE;
DROP TABLE IF EXISTS ratings CASCADE;
DROP TABLE IF EXISTS cancellations CASCADE;
DROP TABLE IF EXISTS payment_transactions CASCADE;
DROP TABLE IF EXISTS payments CASCADE;
DROP TABLE IF EXISTS fare_details CASCADE;
DROP TABLE IF EXISTS ride_status_history CASCADE;
DROP TABLE IF EXISTS driver_assignments CASCADE;
DROP TABLE IF EXISTS rides CASCADE;
DROP TABLE IF EXISTS vehicles CASCADE;
DROP TABLE IF EXISTS ride_categories CASCADE;
DROP TABLE IF EXISTS admins CASCADE;
DROP TABLE IF EXISTS drivers CASCADE;
DROP TABLE IF EXISTS customers CASCADE;

-- ============================================================================
-- 1. CUSTOMERS
-- Purpose: Stores registered passengers who book and pay for taxi rides.
-- ============================================================================
CREATE TABLE customers (
    customer_id     SERIAL PRIMARY KEY,
    full_name       VARCHAR(100) NOT NULL,
    email           VARCHAR(120) NOT NULL UNIQUE,
    phone_number    VARCHAR(15)  NOT NULL UNIQUE,
    password_hash   VARCHAR(255) NOT NULL,
    home_address    TEXT,
    account_status  VARCHAR(20)  NOT NULL DEFAULT 'Active',
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_customer_phone CHECK (phone_number ~ '^[6-9][0-9]{9}$'),
    CONSTRAINT chk_customer_status CHECK (account_status IN ('Active', 'Suspended', 'Deleted'))
);

-- ============================================================================
-- 2. DRIVERS
-- Purpose: Stores registered taxi drivers, license info, and live availability.
-- ============================================================================
CREATE TABLE drivers (
    driver_id           SERIAL PRIMARY KEY,
    full_name           VARCHAR(100) NOT NULL,
    email               VARCHAR(120) NOT NULL UNIQUE,
    phone_number        VARCHAR(15)  NOT NULL UNIQUE,
    password_hash       VARCHAR(255) NOT NULL,
    license_number      VARCHAR(30)  NOT NULL UNIQUE,
    availability_status VARCHAR(20)  NOT NULL DEFAULT 'Offline',
    avg_rating          NUMERIC(3,2) NOT NULL DEFAULT 5.00,
    total_trips         INTEGER      NOT NULL DEFAULT 0,
    account_status      VARCHAR(20)  NOT NULL DEFAULT 'Active',
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_driver_phone CHECK (phone_number ~ '^[6-9][0-9]{9}$'),
    CONSTRAINT chk_driver_availability CHECK (availability_status IN ('Available', 'Busy', 'Offline')),
    CONSTRAINT chk_driver_rating CHECK (avg_rating >= 1.00 AND avg_rating <= 5.00),
    CONSTRAINT chk_driver_trips CHECK (total_trips >= 0),
    CONSTRAINT chk_driver_status CHECK (account_status IN ('Active', 'Suspended', 'Inactive'))
);

-- ============================================================================
-- 3. RIDE_CATEGORIES
-- Purpose: Defines taxi tiers (Mini, Sedan, SUV) and base pricing rules.
-- ============================================================================
CREATE TABLE ride_categories (
    category_id     SERIAL PRIMARY KEY,
    category_name   VARCHAR(30)  NOT NULL UNIQUE,
    base_fare       NUMERIC(8,2) NOT NULL,
    per_km_rate     NUMERIC(8,2) NOT NULL,
    per_min_rate    NUMERIC(8,2) NOT NULL DEFAULT 1.50,
    minimum_fare    NUMERIC(8,2) NOT NULL,
    capacity        INTEGER      NOT NULL,
    description     TEXT,
    CONSTRAINT chk_cat_name CHECK (category_name IN ('Mini', 'Sedan', 'SUV')),
    CONSTRAINT chk_cat_fares CHECK (base_fare > 0 AND per_km_rate > 0 AND per_min_rate >= 0 AND minimum_fare >= base_fare),
    CONSTRAINT chk_cat_capacity CHECK (capacity BETWEEN 1 AND 8)
);

-- ============================================================================
-- 4. VEHICLES
-- Purpose: Stores taxi vehicles mapped 1:1 to a driver and N:1 to a category.
-- ============================================================================
CREATE TABLE vehicles (
    vehicle_id          SERIAL PRIMARY KEY,
    driver_id           INTEGER     NOT NULL UNIQUE REFERENCES drivers(driver_id) ON DELETE CASCADE,
    category_id         INTEGER     NOT NULL REFERENCES ride_categories(category_id) ON DELETE RESTRICT,
    registration_number VARCHAR(20) NOT NULL UNIQUE,
    model_name          VARCHAR(60) NOT NULL,
    color               VARCHAR(30) NOT NULL,
    manufacturing_year  INTEGER     NOT NULL,
    is_active           BOOLEAN     NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_vehicle_year CHECK (manufacturing_year BETWEEN 2010 AND 2027),
    CONSTRAINT chk_vehicle_reg CHECK (registration_number ~ '^[A-Z]{2}[0-9]{2}[A-Z]{1,2}[0-9]{4}$')
);

-- ============================================================================
-- 5. ADMINS
-- Purpose: Stores system administrators for monitoring and governance.
-- ============================================================================
CREATE TABLE admins (
    admin_id        SERIAL PRIMARY KEY,
    full_name       VARCHAR(100) NOT NULL,
    email           VARCHAR(120) NOT NULL UNIQUE,
    phone_number    VARCHAR(15)  NOT NULL UNIQUE,
    password_hash   VARCHAR(255) NOT NULL,
    role_level      VARCHAR(30)  NOT NULL DEFAULT 'OperationsAdmin',
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_admin_role CHECK (role_level IN ('SuperAdmin', 'OperationsAdmin', 'FinanceAdmin'))
);

-- ============================================================================
-- 6. RIDES
-- Purpose: Central booking entity tracking pickup, drop, estimates, and status.
-- ============================================================================
CREATE TABLE rides (
    ride_id               SERIAL PRIMARY KEY,
    customer_id           INTEGER      NOT NULL REFERENCES customers(customer_id) ON DELETE RESTRICT,
    category_id           INTEGER      NOT NULL REFERENCES ride_categories(category_id) ON DELETE RESTRICT,
    pickup_location       VARCHAR(200) NOT NULL,
    drop_location         VARCHAR(200) NOT NULL,
    estimated_distance_km NUMERIC(6,2) NOT NULL,
    estimated_duration_min INTEGER     NOT NULL DEFAULT 15,
    estimated_fare        NUMERIC(10,2) NOT NULL,
    status                VARCHAR(20)  NOT NULL DEFAULT 'Requested',
    requested_at          TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    started_at            TIMESTAMPTZ,
    completed_at          TIMESTAMPTZ,
    CONSTRAINT chk_ride_distance CHECK (estimated_distance_km > 0 AND estimated_distance_km <= 500),
    CONSTRAINT chk_ride_duration CHECK (estimated_duration_min > 0),
    CONSTRAINT chk_ride_est_fare CHECK (estimated_fare > 0),
    CONSTRAINT chk_ride_status CHECK (status IN ('Requested', 'Assigned', 'Accepted', 'Ongoing', 'Completed', 'Cancelled')),
    CONSTRAINT chk_ride_locations CHECK (pickup_location <> drop_location),
    CONSTRAINT chk_ride_timestamps CHECK (
        (started_at IS NULL OR started_at >= requested_at) AND
        (completed_at IS NULL OR (started_at IS NOT NULL AND completed_at >= started_at))
    )
);

-- ============================================================================
-- 7. DRIVER_ASSIGNMENTS
-- Purpose: Maps rides to assigned drivers and vehicles, tracking accept/reject.
-- ============================================================================
CREATE TABLE driver_assignments (
    assignment_id     SERIAL PRIMARY KEY,
    ride_id           INTEGER     NOT NULL REFERENCES rides(ride_id) ON DELETE CASCADE,
    driver_id         INTEGER     NOT NULL REFERENCES drivers(driver_id) ON DELETE RESTRICT,
    vehicle_id        INTEGER     NOT NULL REFERENCES vehicles(vehicle_id) ON DELETE RESTRICT,
    assignment_status VARCHAR(20) NOT NULL DEFAULT 'Pending',
    assigned_at       TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    responded_at      TIMESTAMPTZ,
    CONSTRAINT chk_assignment_status CHECK (assignment_status IN ('Pending', 'Accepted', 'Rejected', 'Cancelled', 'Completed'))
);

-- ============================================================================
-- 8. RIDE_STATUS_HISTORY
-- Purpose: Immutable audit trail of every ride status transition (trigger-fed).
-- ============================================================================
CREATE TABLE ride_status_history (
    history_id  SERIAL PRIMARY KEY,
    ride_id     INTEGER     NOT NULL REFERENCES rides(ride_id) ON DELETE CASCADE,
    old_status  VARCHAR(20),
    new_status  VARCHAR(20) NOT NULL,
    changed_by  VARCHAR(50) NOT NULL DEFAULT 'System',
    remarks     TEXT,
    changed_at  TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- 9. FARE_DETAILS
-- Purpose: Stores itemized final fare breakdown (1:1 with rides).
-- ============================================================================
CREATE TABLE fare_details (
    fare_id          SERIAL PRIMARY KEY,
    ride_id          INTEGER       NOT NULL UNIQUE REFERENCES rides(ride_id) ON DELETE CASCADE,
    base_fare        NUMERIC(8,2)  NOT NULL,
    distance_fare    NUMERIC(8,2)  NOT NULL,
    time_fare        NUMERIC(8,2)  NOT NULL DEFAULT 0.00,
    surge_multiplier NUMERIC(4,2)  NOT NULL DEFAULT 1.00,
    tax_amount       NUMERIC(8,2)  NOT NULL DEFAULT 0.00,
    discount_amount  NUMERIC(8,2)  NOT NULL DEFAULT 0.00,
    total_fare       NUMERIC(10,2) NOT NULL,
    finalized_at     TIMESTAMPTZ   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_fare_amounts CHECK (
        base_fare >= 0 AND distance_fare >= 0 AND time_fare >= 0 AND
        surge_multiplier >= 1.00 AND tax_amount >= 0 AND discount_amount >= 0 AND total_fare >= 0
    )
);

-- ============================================================================
-- 10. PAYMENTS
-- Purpose: Stores payment records for rides (UPI, Cash, Card).
-- ============================================================================
CREATE TABLE payments (
    payment_id      SERIAL PRIMARY KEY,
    ride_id         INTEGER       NOT NULL REFERENCES rides(ride_id) ON DELETE RESTRICT,
    customer_id     INTEGER       NOT NULL REFERENCES customers(customer_id) ON DELETE RESTRICT,
    amount          NUMERIC(10,2) NOT NULL,
    payment_method  VARCHAR(20)   NOT NULL,
    payment_status  VARCHAR(20)   NOT NULL DEFAULT 'Initiated',
    paid_at         TIMESTAMPTZ   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_payment_amount CHECK (amount > 0),
    CONSTRAINT chk_payment_method CHECK (payment_method IN ('UPI', 'Cash', 'Card')),
    CONSTRAINT chk_payment_status CHECK (payment_status IN ('Initiated', 'Success', 'Failed', 'Refunded'))
);

-- ============================================================================
-- 11. PAYMENT_TRANSACTIONS
-- Purpose: Gateway-level attempt & audit logs for each payment.
-- ============================================================================
CREATE TABLE payment_transactions (
    transaction_id  SERIAL PRIMARY KEY,
    payment_id      INTEGER      NOT NULL REFERENCES payments(payment_id) ON DELETE CASCADE,
    gateway_ref     VARCHAR(60)  NOT NULL UNIQUE,
    attempt_status  VARCHAR(20)  NOT NULL,
    failure_reason  TEXT,
    attempted_at    TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_txn_status CHECK (attempt_status IN ('Initiated', 'Success', 'Failed', 'Refunded'))
);

-- ============================================================================
-- 12. CANCELLATIONS
-- Purpose: Records cancelled rides, who cancelled, reason, and fee.
-- ============================================================================
CREATE TABLE cancellations (
    cancellation_id  SERIAL PRIMARY KEY,
    ride_id          INTEGER      NOT NULL UNIQUE REFERENCES rides(ride_id) ON DELETE CASCADE,
    cancelled_by     VARCHAR(20)  NOT NULL,
    reason           TEXT         NOT NULL,
    cancellation_fee NUMERIC(8,2) NOT NULL DEFAULT 0.00,
    cancelled_at     TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_cancel_by CHECK (cancelled_by IN ('Customer', 'Driver', 'Admin')),
    CONSTRAINT chk_cancel_fee CHECK (cancellation_fee >= 0)
);

-- ============================================================================
-- 13. RATINGS
-- Purpose: Customer feedback and 1-5 star rating for completed rides.
-- ============================================================================
CREATE TABLE ratings (
    rating_id    SERIAL PRIMARY KEY,
    ride_id      INTEGER     NOT NULL UNIQUE REFERENCES rides(ride_id) ON DELETE CASCADE,
    customer_id  INTEGER     NOT NULL REFERENCES customers(customer_id) ON DELETE RESTRICT,
    driver_id    INTEGER     NOT NULL REFERENCES drivers(driver_id) ON DELETE RESTRICT,
    score        INTEGER     NOT NULL,
    feedback     TEXT,
    rated_at     TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_rating_score CHECK (score BETWEEN 1 AND 5)
);

-- ============================================================================
-- 14. DRIVER_LOCATIONS
-- Purpose: Tracks driver GPS coordinates and current Tumakuru/Bengaluru area.
-- ============================================================================
CREATE TABLE driver_locations (
    location_id   SERIAL PRIMARY KEY,
    driver_id     INTEGER      NOT NULL REFERENCES drivers(driver_id) ON DELETE CASCADE,
    current_area  VARCHAR(120) NOT NULL,
    latitude      NUMERIC(9,6) NOT NULL,
    longitude     NUMERIC(9,6) NOT NULL,
    updated_at    TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_lat CHECK (latitude BETWEEN -90 AND 90),
    CONSTRAINT chk_lon CHECK (longitude BETWEEN -180 AND 180)
);

-- ============================================================================
-- 15. COMPLAINTS
-- Purpose: Tracks customer/driver grievances and admin resolution status.
-- ============================================================================
CREATE TABLE complaints (
    complaint_id      SERIAL PRIMARY KEY,
    ride_id           INTEGER     NOT NULL REFERENCES rides(ride_id) ON DELETE CASCADE,
    customer_id       INTEGER     NOT NULL REFERENCES customers(customer_id) ON DELETE RESTRICT,
    driver_id         INTEGER     REFERENCES drivers(driver_id) ON DELETE SET NULL,
    category          VARCHAR(40) NOT NULL,
    description       TEXT        NOT NULL,
    resolution_status VARCHAR(20) NOT NULL DEFAULT 'Open',
    created_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    resolved_at       TIMESTAMPTZ,
    CONSTRAINT chk_complaint_cat CHECK (category IN ('Overcharging', 'DriverBehavior', 'VehicleCondition', 'RouteIssue', 'AppPayment', 'Other')),
    CONSTRAINT chk_complaint_status CHECK (resolution_status IN ('Open', 'InProgress', 'Resolved', 'Closed'))
);

-- ============================================================================
-- 16. LOGIN_HISTORY
-- Purpose: Audit log of Customer, Driver, and Admin login attempts.
-- ============================================================================
CREATE TABLE login_history (
    login_id      SERIAL PRIMARY KEY,
    user_role     VARCHAR(20) NOT NULL,
    user_id       INTEGER     NOT NULL,
    ip_address    VARCHAR(45) NOT NULL DEFAULT '127.0.0.1',
    login_status  VARCHAR(20) NOT NULL DEFAULT 'Success',
    login_time    TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_login_role CHECK (user_role IN ('Customer', 'Driver', 'Admin')),
    CONSTRAINT chk_login_status CHECK (login_status IN ('Success', 'Failed'))
);
