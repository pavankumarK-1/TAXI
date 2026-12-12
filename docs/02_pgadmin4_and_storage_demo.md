# 2. pgAdmin 4 Inspection Guide & Before/After Storage Demonstrations

## 2.1 How to Inspect Tables, Constraints, and Data in pgAdmin 4

1. **Open pgAdmin 4** on Windows and connect to your local PostgreSQL server.
2. **Navigate to the Database**:
   `Servers` → `PostgreSQL 16` (or your version) → `Databases` → `taxibookingdb` → `Schemas` → `public` → `Tables`
3. **View Stored Rows (Physical Data)**:
   - Right-click any table (e.g., `rides`) → **View/Edit Data** → **All Rows** (or **Last 100 Rows**).
4. **Inspect Table Structure, Constraints, Indexes, and Foreign Keys**:
   - Expand any table in the left Object Browser:
     - `Columns` → Shows column names, data types, `NOT NULL`, `DEFAULT`.
     - `Constraints` → Shows Primary Keys (`pk`), Foreign Keys (`fk`), `UNIQUE`, and `CHECK` constraints.
     - `Indexes` → Shows B-Tree indexes and Partial Unique Indexes (`uq_active_driver_assignment`, `uq_one_successful_payment_per_ride`).
     - `Triggers` → Shows attached triggers (`trg_guard_ride_status_transition`, `trg_log_ride_status_change`, etc.).
5. **Run SQL Scripts in Sequence**:
   - Click `taxibookingdb` → **Tools** → **Query Tool** (or press `Alt+Shift+Q`).
   - Open and execute `02_create_tables.sql` through `09_queries_30_plus.sql`.

---

## 2.2 Before / Execute / After Data Storage Demonstrations

Below are the exact **Before → Execute → After** state changes for every major taxi booking operation.

---

### Operation 1: Customer Books a Taxi (`sp_create_booking`)

**What Happens:**
Customer `Ananya Rao` (`customer_id = 2`) requests a `Mini` (`category_id = 1`) ride from `SS Puram, Tumakuru` to `Tumakuru Railway Station` (`6.00 km`, `18 min`). The procedure calculates the estimated fare via `fn_estimate_fare()` and inserts into `rides`. Trigger `trg_log_ride_status_change` automatically inserts into `ride_status_history`.

**Tables Affected:** `rides` (INSERT), `ride_status_history` (AUTO-INSERT via trigger).

**BEFORE TRANSACTION:**
```sql
SELECT ride_id, customer_id, status, estimated_fare FROM rides ORDER BY ride_id DESC LIMIT 2;
```
| ride_id | customer_id | status | estimated_fare |
| :--- | :--- | :--- | :--- |
| 22 | 4 | Cancelled | 473.00 |
| 21 | 2 | Cancelled | 97.00 |

**EXECUTE TRANSACTION:**
```sql
BEGIN;
    CALL sp_create_booking(2, 1, 'SS Puram, Tumakuru', 'Tumakuru Railway Station', 6.00, 18, NULL);
COMMIT;
```

**AFTER TRANSACTION:**
```sql
SELECT ride_id, customer_id, category_id, estimated_fare, status FROM rides WHERE ride_id = 23;
SELECT history_id, ride_id, old_status, new_status, changed_by FROM ride_status_history WHERE ride_id = 23;
```
`rides`:
| ride_id | customer_id | category_id | estimated_fare | status |
| :--- | :--- | :--- | :--- | :--- |
| 23 | 2 | 1 | 139.00 | Requested |

`ride_status_history`:
| history_id | ride_id | old_status | new_status | changed_by |
| :--- | :--- | :--- | :--- | :--- |
| 23 | 23 | NULL | Requested | postgres |

---

### Operation 2: Atomic Driver Assignment (`sp_assign_driver`)

**What Happens:**
Driver `Manjunath Gowda` (`driver_id = 1`, `Mini` vehicle `KA06AB1021`) is locked with `FOR UPDATE` and assigned to `ride_id = 23`.

**Tables Affected:** `driver_assignments` (INSERT), `rides` (UPDATE), `drivers` (UPDATE), `ride_status_history` (AUTO-INSERT).

**BEFORE TRANSACTION:**
`drivers`: `driver_id = 1`, `availability_status = 'Available'`
`rides`: `ride_id = 23`, `status = 'Requested'`
`driver_assignments`: No row for `ride_id = 23`.

**EXECUTE TRANSACTION:**
```sql
BEGIN;
    CALL sp_assign_driver(23, 1);
COMMIT;
```

**AFTER TRANSACTION:**
`drivers`: `driver_id = 1`, `availability_status = 'Busy'`
`rides`: `ride_id = 23`, `status = 'Assigned'`
`driver_assignments`:
| assignment_id | ride_id | driver_id | vehicle_id | assignment_status |
| :--- | :--- | :--- | :--- | :--- |
| 19 | 23 | 1 | 1 | Pending |

`ride_status_history`: New row `(23, 'Requested', 'Assigned')`.

---

### Operation 3: Driver Accepts & Starts Ride (`sp_driver_respond`, `sp_start_ride`)

**EXECUTE TRANSACTION:**
```sql
BEGIN;
    CALL sp_driver_respond(23, 1, TRUE);
    CALL sp_start_ride(23, 1);
COMMIT;
```

**AFTER TRANSACTION:**
- `driver_assignments`: `assignment_status = 'Accepted'`, `responded_at` populated.
- `rides`: `status = 'Ongoing'`, `started_at` populated.
- `ride_status_history`: Two new rows (`Assigned -> Accepted`, `Accepted -> Ongoing`).

---

### Operation 4: Complete Ride & Finalize Fare (`sp_complete_ride`)

**What Happens:**
Ride 23 finishes with actual distance `6.40 km` and a ₹10.00 discount. Ride status becomes `Completed`, driver becomes `Available`, `total_trips` increments, and `fare_details` is inserted.

**EXECUTE TRANSACTION:**
```sql
BEGIN;
    CALL sp_complete_ride(23, 1, 6.40, 1.00, 10.00);
COMMIT;
```

**AFTER TRANSACTION:**
- `rides`: `status = 'Completed'`, `completed_at` populated.
- `drivers`: `driver_id = 1`, `availability_status = 'Available'`, `total_trips = 4`.
- `driver_assignments`: `assignment_status = 'Completed'`.
- `fare_details`:
| fare_id | ride_id | base_fare | distance_fare | time_fare | tax_amount | discount_amount | total_fare |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 13 | 23 | 40.00 | 76.80 | 27.00 | 7.19 | 10.00 | 140.99 |

---

### Operation 5: Payment Processing (`sp_process_payment`)

**What Happens:**
Customer pays ₹140.99 via `Cash`. Trigger `trg_audit_payment_transaction` automatically logs gateway audit entries in `payment_transactions`.

**EXECUTE TRANSACTION:**
```sql
BEGIN;
    CALL sp_process_payment(23, 2, 'Cash', FALSE);
COMMIT;
```

**AFTER TRANSACTION:**
- `payments`: `(payment_id=14, ride_id=23, customer_id=2, amount=140.99, payment_method='Cash', payment_status='Success')`
- `payment_transactions`: Two audit rows (`Initiated`, `Success`) automatically created by trigger.

---

### Operation 6: Customer Rates Driver (`INSERT INTO ratings`)

**What Happens:**
Customer gives 5 stars. Trigger `trg_update_driver_avg_rating` recalculates `drivers.avg_rating`.

**EXECUTE TRANSACTION:**
```sql
BEGIN;
    INSERT INTO ratings (ride_id, customer_id, driver_id, score, feedback)
    VALUES (23, 2, 1, 5, 'Clean cab and smooth ride to station');
COMMIT;
```

**AFTER TRANSACTION:**
- `ratings`: New row for `ride_id = 23`, `score = 5`.
- `drivers`: `avg_rating` for `driver_id = 1` automatically updated.
