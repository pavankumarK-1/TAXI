# 1. Database Architecture, ER Diagram & Normalized Schema

## 1.1 System & Database Architecture

The **Taxi Booking and Transaction Management System** follows a classic **Three-Tier Database-Centric Architecture** designed for PostgreSQL and inspected via pgAdmin 4:

```mermaid
flowchart TB
    subgraph ClientTier["Presentation / Client Layer"]
        C["Customer Role<br/>(Book, Track, Pay, Rate, Cancel)"]
        D["Driver Role<br/>(Accept/Reject, Start/Complete, Earnings)"]
        A["Admin Role<br/>(Monitor Rides, Revenue, Complaints)"]
        PG["pgAdmin 4 Query Tool & Object Browser<br/>(Direct SQL Execution & Storage Inspection)"]
    end

    subgraph LogicTier["Database Logic & Transaction Layer (PostgreSQL)"]
        SP["Stored Procedures & Functions<br/>(fn_estimate_fare, sp_book_taxi, sp_process_payment, etc.)"]
        TR["Triggers<br/>(Status Audit, Driver Availability, Transition Guard, Payment Audit)"]
        VW["Views<br/>(Active Rides, Ride History, Admin Dashboard, Revenue Summary)"]
        TX["Transaction & Concurrency Control<br/>(BEGIN, SAVEPOINT, COMMIT, ROLLBACK, FOR UPDATE)"]
    end

    subgraph StorageTier["Physical Storage Layer (PostgreSQL Tables - 3NF)"]
        T1["Core Entities:<br/>customers, drivers, vehicles, admins, ride_categories"]
        T2["Operational & Assignment:<br/>rides, driver_assignments, driver_locations, ride_status_history"]
        T3["Billing & Payments:<br/>fare_details, payments, payment_transactions"]
        T4["Feedback & Audit:<br/>ratings, complaints, cancellations, login_history"]
    end

    C & D & A & PG --> SP & VW & TX
    SP & TX --> T1 & T2 & T3 & T4
    TR -.->|"Automatically fires on INSERT/UPDATE"| T2 & T3
```

---

## 1.2 Complete Taxi Booking Workflow

```mermaid
flowchart LR
    R1["1. Customer Registration<br/>(customers)"] --> R2["2. Login<br/>(login_history)"]
    R2 --> R3["3. Search Taxi & Fare Estimate<br/>(ride_categories, driver_locations)"]
    R3 --> R4["4. Book Taxi<br/>(rides: Requested)"]
    R4 --> R5["5. Driver Assignment<br/>(driver_assignments, drivers: Busy)"]
    R5 --> R6{"6. Driver Response"}
    R6 -- "Accept" --> R7["7. Ride Accepted<br/>(rides: Accepted)"]
    R6 -- "Reject" --> R4
    R7 --> R8["8. Ride Started<br/>(rides: Ongoing)"]
    R8 --> R9["9. Ride Completed & Fare Finalized<br/>(rides: Completed, fare_details, drivers: Available)"]
    R9 --> R10["10. Payment Initiated<br/>(payments, payment_transactions)"]
    R10 -- "Success" --> R11["11. Rating & Feedback<br/>(ratings)"]
    R10 -- "Failure" --> R10
    R11 --> R12["12. Booking History<br/>(Views)"]
    R4 -. "Cancel" .-> C1["Cancelled<br/>(cancellations, drivers: Available)"]
    R7 -. "Cancel" .-> C1
```

---

## 1.3 Transaction Flow Diagram (Atomic Booking & Payment)

```mermaid
sequenceDiagram
    autonumber
    participant Client as Customer / pgAdmin 4
    participant Proc as sp_book_taxi()
    participant Rides as rides
    participant Drivers as drivers
    participant Assign as driver_assignments
    participant Hist as ride_status_history

    Client->>Proc: BEGIN; CALL sp_book_taxi(...)
    Proc->>Drivers: SELECT ... FOR UPDATE (Lock available driver)
    alt Driver Available
        Proc->>Rides: INSERT (status = 'Assigned')
        Note over Hist: Trigger trg_log_ride_status fires automatically
        Proc->>Assign: INSERT (assignment_status = 'Pending')
        Proc->>Drivers: UPDATE availability_status = 'Busy'
        Proc-->>Client: COMMIT (All 4 tables updated atomically)
    else No Driver Available / Error
        Proc-->>Client: ROLLBACK (Zero partial records stored)
    end
```

---

## 1.4 Entity-Relationship (ER) Diagram

```mermaid
erDiagram
    CUSTOMERS ||--o{ RIDES : "books"
    CUSTOMERS ||--o{ PAYMENTS : "makes"
    CUSTOMERS ||--o{ RATINGS : "gives"
    CUSTOMERS ||--o{ COMPLAINTS : "files"

    RIDE_CATEGORIES ||--o{ VEHICLES : "categorizes"
    RIDE_CATEGORIES ||--o{ RIDES : "selected_for"

    DRIVERS ||--|| VEHICLES : "owns_or_drives"
    DRIVERS ||--o{ DRIVER_ASSIGNMENTS : "receives"
    DRIVERS ||--o{ DRIVER_LOCATIONS : "updates"
    DRIVERS ||--o{ RATINGS : "receives"
    DRIVERS ||--o{ COMPLAINTS : "reported_in"

    RIDES ||--o{ DRIVER_ASSIGNMENTS : "assigned_via"
    RIDES ||--o{ RIDE_STATUS_HISTORY : "tracks_status"
    RIDES ||--|| FARE_DETAILS : "has_fare"
    RIDES ||--o{ PAYMENTS : "paid_by"
    RIDES ||--o| CANCELLATIONS : "may_have"
    RIDES ||--o| RATINGS : "rated_in"
    RIDES ||--o{ COMPLAINTS : "has_complaints"

    PAYMENTS ||--o{ PAYMENT_TRANSACTIONS : "logs_attempts"

    CUSTOMERS {
        int customer_id PK
        varchar full_name
        varchar email UK
        varchar phone_number UK
        varchar password_hash
        text home_address
        varchar account_status
        timestamp created_at
    }

    DRIVERS {
        int driver_id PK
        varchar full_name
        varchar email UK
        varchar phone_number UK
        varchar license_number UK
        varchar availability_status
        numeric avg_rating
        varchar account_status
        timestamp created_at
    }

    VEHICLES {
        int vehicle_id PK
        int driver_id FK
        int category_id FK
        varchar registration_number UK
        varchar model_name
        varchar color
        int manufacturing_year
        boolean is_active
    }

    ADMINS {
        int admin_id PK
        varchar full_name
        varchar email UK
        varchar phone_number UK
        varchar role_level
        timestamp created_at
    }

    RIDE_CATEGORIES {
        int category_id PK
        varchar category_name UK
        numeric base_fare
        numeric per_km_rate
        numeric per_min_rate
        numeric minimum_fare
        int capacity
    }

    RIDES {
        int ride_id PK
        int customer_id FK
        int category_id FK
        varchar pickup_location
        varchar drop_location
        numeric estimated_distance_km
        numeric estimated_fare
        varchar status
        timestamp requested_at
        timestamp started_at
        timestamp completed_at
    }

    DRIVER_ASSIGNMENTS {
        int assignment_id PK
        int ride_id FK
        int driver_id FK
        int vehicle_id FK
        varchar assignment_status
        timestamp assigned_at
        timestamp responded_at
    }

    RIDE_STATUS_HISTORY {
        int history_id PK
        int ride_id FK
        varchar old_status
        varchar new_status
        varchar changed_by
        timestamp changed_at
    }

    FARE_DETAILS {
        int fare_id PK
        int ride_id FK
        numeric base_fare
        numeric distance_fare
        numeric time_fare
        numeric surge_multiplier
        numeric tax_amount
        numeric discount_amount
        numeric total_fare
    }

    PAYMENTS {
        int payment_id PK
        int ride_id FK
        int customer_id FK
        numeric amount
        varchar payment_method
        varchar payment_status
        timestamp paid_at
    }

    PAYMENT_TRANSACTIONS {
        int transaction_id PK
        int payment_id FK
        varchar gateway_ref UK
        varchar attempt_status
        varchar failure_reason
        timestamp attempted_at
    }

    CANCELLATIONS {
        int cancellation_id PK
        int ride_id FK
        varchar cancelled_by
        text reason
        numeric cancellation_fee
        timestamp cancelled_at
    }

    RATINGS {
        int rating_id PK
        int ride_id FK
        int customer_id FK
        int driver_id FK
        int score
        text feedback
        timestamp rated_at
    }

    DRIVER_LOCATIONS {
        int location_id PK
        int driver_id FK
        varchar current_area
        numeric latitude
        numeric longitude
        timestamp updated_at
    }

    COMPLAINTS {
        int complaint_id PK
        int ride_id FK
        int customer_id FK
        int driver_id FK
        varchar category
        text description
        varchar resolution_status
        timestamp created_at
    }

    LOGIN_HISTORY {
        int login_id PK
        varchar user_role
        int user_id
        varchar ip_address
        varchar login_status
        timestamp login_time
    }
```

---

## 1.5 Relationships Explained (Simple Language)

1. **One-to-One (1:1)**:
   - `drivers` ↔ `vehicles`: Each active driver is mapped to one primary vehicle (`UNIQUE` on `driver_id` in `vehicles`).
   - `rides` ↔ `fare_details`: Each ride has one finalized fare breakdown (`UNIQUE` on `ride_id` in `fare_details`).
   - `rides` ↔ `cancellations`: A ride can be cancelled at most once (`UNIQUE` on `ride_id` in `cancellations`).
   - `rides` ↔ `ratings`: A completed ride receives at most one rating (`UNIQUE` on `ride_id` in `ratings`).
2. **One-to-Many (1:N)**:
   - `customers` → `rides`: One customer can book many rides.
   - `ride_categories` → `rides` and `vehicles`: One category (Mini, Sedan, SUV) applies to many vehicles and rides.
   - `rides` → `ride_status_history`: One ride generates multiple status change records over its lifecycle.
   - `rides` → `driver_assignments`: One ride can have multiple assignment attempts if an earlier driver rejects.
   - `payments` → `payment_transactions`: One payment record can have multiple gateway attempts (e.g., first failed, second succeeded).
   - `drivers` → `driver_locations`: One driver has location history/updates.

---

## 1.6 Normalization Proof (1NF → 2NF → 3NF)

1. **First Normal Form (1NF)**:
   - Every table has a single-valued atomic primary key (`SERIAL`/`IDENTITY`).
   - No repeating groups or multi-valued columns (e.g., ride status changes are stored in `ride_status_history` instead of comma-separated strings; payment attempts are in `payment_transactions`).
2. **Second Normal Form (2NF)**:
   - All tables are in 1NF and use single-column surrogate primary keys (`customer_id`, `ride_id`, etc.), so there are **no partial dependencies** on a composite key.
3. **Third Normal Form (3NF)**:
   - No transitive dependencies exist:
     - Category pricing (`base_fare`, `per_km_rate`) is stored in `ride_categories`, not repeated in `vehicles` or `drivers`.
     - Vehicle details (`model_name`, `registration_number`) are stored in `vehicles`, not inside `drivers` or `rides`.
     - Fare breakdown (`tax_amount`, `surge_multiplier`, `distance_fare`) is separated into `fare_details` rather than cluttering `rides` or `payments`.
     - Cancellation reason and fee are separated into `cancellations` rather than leaving `NULL` columns on every non-cancelled row in `rides`.
