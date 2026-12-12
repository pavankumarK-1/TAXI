# 3. BE ISE DBMS Academic Project Report

**Project Title:** Taxi Booking and Transaction Management System Using PostgreSQL  
**Department:** Information Science and Engineering  
**Database Engine:** PostgreSQL (managed via pgAdmin 4)

---

## 1. Abstract
The **Taxi Booking and Transaction Management System** is a relational database-centric application modeled after modern ride-hailing platforms (Ola/Uber). Built using **PostgreSQL** and inspected through **pgAdmin 4**, the project demonstrates end-to-end relational database design (3NF across 16 normalized tables), referential integrity, stored procedures, triggers, views, concurrency control (`SELECT ... FOR UPDATE`), and strict **ACID** transaction management. Every real-world operation—from customer registration and atomic driver assignment to ride completion, fare finalization, payment processing, and rating—is persisted and auditable directly in physical database tables.

---

## 2. Introduction
Ride-hailing systems rely heavily on transactional accuracy and concurrency control. When thousands of customers book cabs simultaneously, the database must guarantee that two customers are never assigned the same driver, completed rides cannot be cancelled, payments are never duplicated, and every status transition is logged. This project implements those exact guarantees natively inside PostgreSQL.

---

## 3. Problem Statement
Manual or poorly structured booking systems suffer from:
1. **Data Redundancy & Anomalies:** Storing driver, vehicle, fare, and payment details in unnormalized tables causes update and deletion anomalies.
2. **Double-Booking Race Conditions:** Without row-level locking (`FOR UPDATE`) and partial unique indexes, two concurrent requests can assign the same driver.
3. **Partial Failures:** If booking creation succeeds but driver assignment fails without a transaction (`ROLLBACK`), orphaned inconsistent records remain.
4. **Lack of Auditability:** Status changes and failed payment attempts are lost without trigger-driven history tables.

---

## 4. Objectives
- Design a **3NF normalized** relational schema with 16 tables and full constraint enforcement.
- Implement **atomic transactions** (`BEGIN`, `SAVEPOINT`, `COMMIT`, `ROLLBACK`) for all taxi workflows.
- Automate business rules and audit trails using **PL/pgSQL triggers, functions, and stored procedures**.
- Demonstrate **ACID properties** and **concurrency control** directly in pgAdmin 4.
- Provide analytical **views** and **30+ SQL queries** for Customer, Driver, and Admin roles.

---

## 5. Existing System vs. Proposed System

| Aspect | Existing / Naive System | Proposed PostgreSQL System |
| :--- | :--- | :--- |
| Data Storage | Flat files or unnormalized tables | 16 normalized (3NF) PostgreSQL tables |
| Concurrency | Prone to double-booking drivers | Row-level `FOR UPDATE` locking + Partial Unique Index |
| Status Tracking | Overwrites single status column | Trigger-automated `ride_status_history` audit table |
| Payment Safety | Risk of duplicate charges | `uq_one_successful_payment_per_ride` + `payment_transactions` |
| Business Logic | Scattered in application code | Encapsulated in PostgreSQL Procedures, Functions, and Triggers |

---

## 6. Software & Hardware Requirements

### Software Requirements
- **OS:** Windows 10 / 11 (64-bit)
- **RDBMS:** PostgreSQL 14 / 15 / 16
- **DB Administration Tool:** pgAdmin 4

### Hardware Requirements
- **Processor:** Intel Core i3 / AMD Ryzen 3 or higher
- **RAM:** 4 GB minimum (8 GB recommended)
- **Storage:** 2 GB free disk space

---

## 7. Database Design, ER Diagram & Normalization
- See [01_architecture_and_er_diagram.md](file:///d:/GUVI/docs/01_architecture_and_er_diagram.md) for the complete Mermaid ER diagram, architecture diagram, relationship explanations, and 1NF → 2NF → 3NF proof.
- All 16 tables are defined in [02_create_tables.sql](file:///d:/GUVI/sql/02_create_tables.sql).

---

## 8. SQL Implementation, Transactions & ACID Properties
- **Indexes & Partial Unique Constraints:** [03_indexes.sql](file:///d:/GUVI/sql/03_indexes.sql)
- **Stored Functions & Procedures:** [04_functions_and_procedures.sql](file:///d:/GUVI/sql/04_functions_and_procedures.sql)
- **Triggers:** [05_triggers.sql](file:///d:/GUVI/sql/05_triggers.sql)
- **Views:** [06_views.sql](file:///d:/GUVI/sql/06_views.sql)
- **Sample Data:** [07_sample_data.sql](file:///d:/GUVI/sql/07_sample_data.sql)
- **Transactions & ACID Demos:** [08_transactions_and_acid_demos.sql](file:///d:/GUVI/sql/08_transactions_and_acid_demos.sql)

---

## 9. Output Screenshots Checklist (For Project Record)
1. pgAdmin 4 Object Browser showing `taxibookingdb` and all 16 tables.
2. `customers`, `drivers`, `vehicles`, and `ride_categories` table data (`View/Edit Data -> All Rows`).
3. `rides` and `ride_status_history` showing automatic trigger-logged transitions.
4. Execution of `sp_create_booking` and `sp_assign_driver` (Before & After driver `availability_status`).
5. Execution of `sp_complete_ride` and `fare_details` itemized breakdown.
6. Execution of `sp_process_payment` with `SAVEPOINT` and `payment_transactions` audit rows.
7. `vw_admin_dashboard` and `vw_revenue_summary` query outputs.
8. Isolation demo in two pgAdmin 4 Query Tool tabs showing lock wait and conflict prevention.

---

## 10. Results & Conclusion
The system successfully models a complete Ola/Uber-style taxi booking backend in PostgreSQL. Every booking, assignment, ride transition, payment, cancellation, rating, and complaint is validated by constraints and triggers, guaranteeing data integrity and ACID compliance under concurrent workloads.

---

## 11. Future Enhancements
- PostGIS spatial indexing (`GEOGRAPHY` / `GIST`) for nearest-driver radius matching.
- Dynamic surge pricing based on live demand-to-supply ratio per zone.
- REST API backend (Python FastAPI / Node.js) connected to the same PostgreSQL procedures.
- Partitioning `ride_status_history` and `login_history` by month for large-scale production data.
