-- ============================================================================
-- FILE: 05_triggers.sql
-- PURPOSE: Automatic database triggers for status validation, audit logging,
--          driver availability sync, payment audit, and rating recalculation.
-- EXECUTE ON: taxibookingdb
-- ============================================================================

-- 1. TRIGGER FUNCTION: Prevent Invalid Ride Status Transitions
CREATE OR REPLACE FUNCTION fn_guard_ride_status_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    IF OLD.status = 'Completed' THEN
        RAISE EXCEPTION 'Invalid transition: Completed ride % cannot be changed to %.', OLD.ride_id, NEW.status;
    ELSIF OLD.status = 'Cancelled' THEN
        RAISE EXCEPTION 'Invalid transition: Cancelled ride % cannot be changed to %.', OLD.ride_id, NEW.status;
    ELSIF OLD.status = 'Ongoing' AND NEW.status <> 'Completed' THEN
        RAISE EXCEPTION 'Invalid transition: Ongoing ride % can only move to Completed, not %.', OLD.ride_id, NEW.status;
    ELSIF OLD.status = 'Requested' AND NEW.status NOT IN ('Assigned', 'Cancelled') THEN
        RAISE EXCEPTION 'Invalid transition: Requested ride % cannot jump directly to %.', OLD.ride_id, NEW.status;
    ELSIF OLD.status = 'Assigned' AND NEW.status NOT IN ('Accepted', 'Requested', 'Cancelled') THEN
        RAISE EXCEPTION 'Invalid transition: Assigned ride % cannot move to %.', OLD.ride_id, NEW.status;
    ELSIF OLD.status = 'Accepted' AND NEW.status NOT IN ('Ongoing', 'Cancelled') THEN
        RAISE EXCEPTION 'Invalid transition: Accepted ride % cannot move to %.', OLD.ride_id, NEW.status;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_guard_ride_status_transition
BEFORE UPDATE OF status ON rides
FOR EACH ROW
EXECUTE FUNCTION fn_guard_ride_status_transition();

-- 2. TRIGGER FUNCTION: Automatically Record Every Ride Status Change
CREATE OR REPLACE FUNCTION fn_log_ride_status_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO ride_status_history (ride_id, old_status, new_status, changed_by, remarks)
        VALUES (NEW.ride_id, NULL, NEW.status, CURRENT_USER, 'Initial ride record created');
    ELSIF TG_OP = 'UPDATE' AND NEW.status IS DISTINCT FROM OLD.status THEN
        INSERT INTO ride_status_history (ride_id, old_status, new_status, changed_by, remarks)
        VALUES (NEW.ride_id, OLD.status, NEW.status, CURRENT_USER, 'Status updated');
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_log_ride_status_change
AFTER INSERT OR UPDATE OF status ON rides
FOR EACH ROW
EXECUTE FUNCTION fn_log_ride_status_change();

-- 3. TRIGGER FUNCTION: Automatically Sync Driver Availability on Ride End/Cancel
CREATE OR REPLACE FUNCTION fn_sync_driver_availability()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status IN ('Completed', 'Cancelled') AND OLD.status <> NEW.status THEN
        UPDATE drivers d
        SET availability_status = 'Available'
        FROM driver_assignments da
        WHERE da.ride_id = NEW.ride_id
          AND da.driver_id = d.driver_id
          AND d.availability_status = 'Busy';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_sync_driver_availability
AFTER UPDATE OF status ON rides
FOR EACH ROW
EXECUTE FUNCTION fn_sync_driver_availability();

-- 4. TRIGGER FUNCTION: Automatically Maintain Payment Audit Trail
CREATE OR REPLACE FUNCTION fn_audit_payment_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_ref VARCHAR(60);
BEGIN
    v_ref := 'GW-' || NEW.payment_id || '-' || NEW.payment_status || '-' || TO_CHAR(CLOCK_TIMESTAMP(), 'YYYYMMDDHH24MISSMS');

    IF TG_OP = 'INSERT' THEN
        INSERT INTO payment_transactions (payment_id, gateway_ref, attempt_status, failure_reason)
        VALUES (
            NEW.payment_id,
            v_ref,
            NEW.payment_status,
            CASE WHEN NEW.payment_status = 'Failed' THEN 'Payment failed at gateway' ELSE NULL END
        );
    ELSIF TG_OP = 'UPDATE' AND NEW.payment_status IS DISTINCT FROM OLD.payment_status THEN
        INSERT INTO payment_transactions (payment_id, gateway_ref, attempt_status, failure_reason)
        VALUES (
            NEW.payment_id,
            v_ref,
            NEW.payment_status,
            CASE WHEN NEW.payment_status = 'Failed' THEN 'Payment failed at gateway' ELSE NULL END
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_audit_payment_transaction
AFTER INSERT OR UPDATE OF payment_status ON payments
FOR EACH ROW
EXECUTE FUNCTION fn_audit_payment_transaction();

-- 5. TRIGGER FUNCTION: Automatically Update Driver Average Rating
CREATE OR REPLACE FUNCTION fn_update_driver_avg_rating()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE drivers
    SET avg_rating = (
        SELECT ROUND(AVG(score)::NUMERIC, 2)
        FROM ratings
        WHERE driver_id = NEW.driver_id
    )
    WHERE driver_id = NEW.driver_id;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_update_driver_avg_rating
AFTER INSERT OR UPDATE OF score ON ratings
FOR EACH ROW
EXECUTE FUNCTION fn_update_driver_avg_rating();
