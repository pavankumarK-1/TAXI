# 4. Faculty Demonstration Script & Viva Questions (28 Q&As)

## 4.1 Live Faculty Demonstration Script (10-Minute Walkthrough)

1. **Show the Schema (2 min):**
   - Open pgAdmin 4 → `taxibookingdb` → `Schemas` → `public` → `Tables`.
   - Point out all **16 tables**, expand `rides` → show `Constraints` (PK, FK, CHECK) and `Triggers`.
2. **Show Initial Data (1 min):**
   - Run `SELECT * FROM vw_admin_dashboard;` to show live counts (10 customers, 10 drivers, 22 rides, revenue).
   - Show `drivers` (`driver_id = 1` is `Available`).
3. **Live End-to-End Booking Transaction (4 min):**
   - Run **Step 1–5** from `08_transactions_and_acid_demos.sql` one block at a time:
     - `sp_create_booking` → Show `rides` (new row 23, `Requested`) & `ride_status_history` (auto-inserted by trigger!).
     - `sp_assign_driver(23, 1)` → Show `drivers` (`driver_id = 1` now `Busy`) and `driver_assignments`.
     - `sp_driver_respond`, `sp_start_ride`, `sp_complete_ride` → Show `fare_details` and `drivers` back to `Available`.
     - `sp_process_payment` with `SAVEPOINT` → Show `payments` & `payment_transactions`.
     - `INSERT INTO ratings` → Show `drivers.avg_rating` auto-updated by trigger.
4. **Demonstrate ACID & Rollback (3 min):**
   - Run the **Atomicity** block (assigning offline Driver 10 → `ROLLBACK` → count unchanged).
   - Run a **Consistency** violation (cancelling completed Ride 1 → blocked by procedure/trigger).
   - Explain **Isolation** (`FOR UPDATE` + `uq_active_driver_assignment`).

---

## 4.2 Viva Questions & Answers (28 Questions)

1. **Why did you choose PostgreSQL for this project?**  
   PostgreSQL provides full ACID compliance, robust PL/pgSQL stored procedures and triggers, partial unique indexes, `SELECT ... FOR UPDATE` row locking, and strong `CHECK` constraint support.
2. **What is 3NF and how does your database satisfy it?**  
   A table is in 3NF if it is in 2NF and has no transitive dependencies. For example, category rates are in `ride_categories` (not duplicated in `vehicles`), and fare breakdowns are in `fare_details` (not in `rides`).
3. **Why did you separate `payments` and `payment_transactions`?**  
   A single ride payment can have multiple gateway attempts (e.g., an initial `Failed` UPI attempt followed by a `Success` Cash/Card attempt). Separating them preserves 1NF and provides a complete gateway audit trail.
4. **How do you prevent a driver from being assigned two rides at the same time?**  
   Two layers: (1) `sp_assign_driver` uses `SELECT ... FOR UPDATE` to lock the driver row during the transaction, and (2) partial unique index `uq_active_driver_assignment` on `driver_assignments(driver_id) WHERE assignment_status IN ('Pending', 'Accepted')` blocks duplicate active assignments at the storage level.
5. **How do you prevent duplicate payments for the same ride?**  
   Partial unique index `uq_one_successful_payment_per_ride` on `payments(ride_id) WHERE payment_status = 'Success'` ensures at most one successful payment per ride, while still allowing multiple `Failed` attempt records.
6. **What is the difference between a `FUNCTION` and a `PROCEDURE` in PostgreSQL?**  
   Functions (`fn_estimate_fare`) return a value/table and can be called inside `SELECT`. Procedures (`sp_create_booking`) are invoked via `CALL` and are designed for DML workflows and transaction control.
7. **What is a `BEFORE` trigger vs. an `AFTER` trigger in your project?**  
   `trg_guard_ride_status_transition` is a `BEFORE UPDATE` trigger that validates and blocks illegal status jumps before the row changes. `trg_log_ride_status_change` is an `AFTER INSERT OR UPDATE` trigger that records the finalized status change into `ride_status_history`.
8. **What happens if someone tries to cancel a `Completed` ride directly via `UPDATE`?**  
   The `BEFORE UPDATE` trigger `trg_guard_ride_status_transition` raises an exception (`Completed ride cannot be changed to Cancelled`) and aborts the statement.
9. **Explain Atomicity using your taxi booking example.**  
   In `sp_assign_driver`, inserting into `driver_assignments`, updating `rides.status`, and updating `drivers.availability_status` happen inside one transaction. If any step fails, `ROLLBACK` undoes all changes so no partial state is saved.
10. **Explain Consistency using your schema.**  
    `CHECK` constraints (`score BETWEEN 1 AND 5`, `phone_number ~ '^[6-9][0-9]{9}$'`), Foreign Keys, and triggers ensure the database only moves from one valid state to another.
11. **Explain Isolation and how PostgreSQL handles concurrent bookings.**  
    When two transactions try to assign the same driver concurrently, `SELECT ... FOR UPDATE` locks the driver row for the first transaction; the second waits until the first commits, then sees `availability_status = 'Busy'` and fails cleanly.
12. **Explain Durability.**  
    Once `COMMIT` succeeds, PostgreSQL writes the changes to its Write-Ahead Log (WAL) and data files, so committed bookings and payments survive crashes or restarts.
13. **What is a `SAVEPOINT` and where did you use it?**  
    A `SAVEPOINT` creates a rollback marker inside a transaction. In `08_transactions_and_acid_demos.sql`, we set `SAVEPOINT sp_before_payment`, test a failed UPI attempt, `ROLLBACK TO SAVEPOINT`, and retry with Cash without losing the outer transaction.
14. **Why use `ON DELETE RESTRICT` vs `ON DELETE CASCADE`?**  
    We use `RESTRICT` on financial/historical references (e.g., `rides.customer_id`, `payments.ride_id`) so a customer with ride/payment history cannot be accidentally deleted, while `CASCADE` is used on dependent child logs like `ride_status_history` and `driver_locations`.
15. **What is a Partial Index?**  
    An index with a `WHERE` clause (e.g., `WHERE payment_status = 'Success'`). It is smaller, faster, and enforces uniqueness only on a subset of rows.
16. **How is driver availability synchronized?**  
    `sp_assign_driver` sets it to `'Busy'`, `sp_complete_ride` / `sp_cancel_booking` sets it back to `'Available'`, and trigger `trg_sync_driver_availability` acts as a safety net whenever a ride ends or cancels.
17. **What is the difference between `WHERE` and `HAVING`?**  
    `WHERE` filters individual rows before grouping (e.g., `payment_status = 'Success'`), whereas `HAVING` filters aggregated groups after `GROUP BY` (e.g., `HAVING COUNT(ride_id) > 1`).
18. **Why did you create `fare_details` as a 1:1 table with `rides`?**  
    `rides` stores the initial estimate (`estimated_fare`), while `fare_details` is created only upon ride completion with itemized `base_fare`, `distance_fare`, `time_fare`, `surge_multiplier`, `tax_amount`, `discount_amount`, and `total_fare`.
19. **How does `trg_update_driver_avg_rating` work?**  
    Whenever a row is inserted or updated in `ratings`, the trigger recalculates `ROUND(AVG(score), 2)` for that `driver_id` and updates `drivers.avg_rating`.
20. **What is a Correlated Subquery? Give an example from your project.**  
    A subquery that references a column from the outer query. In Query 15, the inner query finds `MAX(fd2.total_fare)` for `r2.customer_id = c.customer_id` to get each customer's most expensive ride.
21. **What is the difference between `LEFT JOIN` and `INNER JOIN` in your queries?**  
    `INNER JOIN` returns only matching rows (e.g., vehicles with drivers), while `LEFT JOIN` in Query 10 returns all customers even if they have ₹0 spending.
22. **What is a `SELF JOIN` and how did you use it?**  
    Joining a table to itself. In Query 13, `driver_locations` is self-joined (`dl1.driver_id < dl2.driver_id`) to find pairs of drivers operating in the same city (Tumakuru or Bengaluru).
23. **What is a View and why did you create 8 views?**  
    A View is a saved virtual table based on a SQL query. Views like `vw_admin_dashboard` and `vw_complete_booking_details` simplify complex multi-table joins for Customers, Drivers, and Admins.
24. **Can a `Cancelled` ride be completed later?**  
    No. `trg_guard_ride_status_transition` treats `Completed` and `Cancelled` as terminal states and blocks any further transition.
25. **How is driver earnings calculated?**  
    `fn_calculate_driver_earnings(driver_id)` aggregates `fare_details.total_fare` for all `Completed` rides of that driver and computes an 80% driver share and 20% platform commission.
26. **What is `SERIAL` in PostgreSQL?**  
    `SERIAL` creates an auto-incrementing 4-byte integer column backed by a PostgreSQL sequence, used for surrogate primary keys like `ride_id` and `customer_id`.
27. **How do you check constraints and indexes in pgAdmin 4?**  
    Expand `taxibookingdb -> Schemas -> public -> Tables -> <table_name> -> Constraints / Indexes` in the left Object Browser.
28. **How would this scale if moved to production?**  
    We can add connection pooling (PgBouncer), PostGIS spatial indexes for live GPS matching, and table partitioning on `ride_status_history` and `login_history`.
