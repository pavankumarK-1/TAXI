# Taxi Booking and Transaction Management System Using PostgreSQL

A complete **BE Information Science and Engineering (DBMS)** academic project implementing a Mini Ola/Uber backend in **PostgreSQL** and **pgAdmin 4**, focused on 3NF relational design, stored procedures, triggers, views, concurrency control, and ACID transaction management.

---

## Project Structure

- **SQL Scripts (Execute in Exact Order in pgAdmin 4)**
  1. [01_create_database.sql](file:///d:/GUVI/sql/01_create_database.sql) — Run on `postgres` database to create `taxibookingdb`.
  2. [02_create_tables.sql](file:///d:/GUVI/sql/02_create_tables.sql) — All 16 normalized (3NF) tables with PK, FK, UNIQUE, NOT NULL, CHECK, and DEFAULT constraints.
  3. [03_indexes.sql](file:///d:/GUVI/sql/03_indexes.sql) — Performance B-Tree indexes + Partial Unique Indexes for concurrency & payment safety.
  4. [04_functions_and_procedures.sql](file:///d:/GUVI/sql/04_functions_and_procedures.sql) — Fare estimation, driver earnings, booking, assignment, ride lifecycle, payment, and cancellation.
  5. [05_triggers.sql](file:///d:/GUVI/sql/05_triggers.sql) — Status transition guard, automatic status history audit, driver availability sync, payment audit, and rating recalculation.
  6. [06_views.sql](file:///d:/GUVI/sql/06_views.sql) — 8 views (`vw_complete_booking_details`, `vw_customer_ride_history`, `vw_driver_ride_history`, `vw_active_rides`, `vw_completed_rides`, `vw_payment_history`, `vw_admin_dashboard`, `vw_revenue_summary`).
  7. [07_sample_data.sql](file:///d:/GUVI/sql/07_sample_data.sql) — 10 customers, 10 drivers, 10 vehicles (Karnataka plates), 3 categories, 22 rides (Tumakuru/Bengaluru), payments, ratings, complaints, and login logs.
  8. [08_transactions_and_acid_demos.sql](file:///d:/GUVI/sql/08_transactions_and_acid_demos.sql) — End-to-end transaction workflow (`BEGIN`, `SAVEPOINT`, `COMMIT`, `ROLLBACK`) + Atomicity, Consistency, Isolation, Durability demos.
  9. [09_queries_30_plus.sql](file:///d:/GUVI/sql/09_queries_30_plus.sql) — 32 SQL queries covering joins, aggregates, subqueries, EXISTS, IN, BETWEEN, DML, views, and transactions.

- **Documentation & Academic Deliverables**
  - [01_architecture_and_er_diagram.md](file:///d:/GUVI/docs/01_architecture_and_er_diagram.md) — System architecture, Mermaid ER diagram, workflow & sequence diagrams, and 1NF/2NF/3NF normalization proof.
  - [02_pgadmin4_and_storage_demo.md](file:///d:/GUVI/docs/02_pgadmin4_and_storage_demo.md) — pgAdmin 4 inspection guide and Before/Execute/After data storage tables.
  - [03_project_report.md](file:///d:/GUVI/docs/03_project_report.md) — Complete BE ISE academic project report.
  - [04_faculty_demo_and_viva.md](file:///d:/GUVI/docs/04_faculty_demo_and_viva.md) — 10-minute faculty demonstration script and 28 viva Q&As.

---

## Quick Start in pgAdmin 4 (Windows)

1. Open **pgAdmin 4** and connect to your PostgreSQL server.
2. Open Query Tool on the default `postgres` database and run [01_create_database.sql](file:///d:/GUVI/sql/01_create_database.sql).
3. Refresh **Databases**, click `taxibookingdb`, and open a new **Query Tool**.
4. Open and execute `02_create_tables.sql` through `07_sample_data.sql` in order.
5. Run `08_transactions_and_acid_demos.sql` and `09_queries_30_plus.sql` step-by-step to demonstrate transactions, ACID properties, and query results.
