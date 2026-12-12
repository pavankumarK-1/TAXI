-- ============================================================================
-- FILE: 01_create_database.sql
-- PURPOSE: Create the TaxiBookingDB database in PostgreSQL.
-- EXECUTION IN PGADMIN 4:
--   1. Connect to the default 'postgres' database.
--   2. Open Query Tool and run ONLY the CREATE DATABASE statement below.
--   3. In pgAdmin 4 Browser: Right-click 'Databases' -> Refresh -> Select 'taxibookingdb'.
--   4. Open a NEW Query Tool on 'taxibookingdb' and execute scripts 02 through 09 in order.
-- ============================================================================

CREATE DATABASE taxibookingdb
    WITH
    OWNER = postgres
    ENCODING = 'UTF8'
    LC_COLLATE = 'English_India.1252'
    LC_CTYPE = 'English_India.1252'
    TEMPLATE = template0;

-- NOTE: If your Windows locale uses 'English_United States.1252' or you prefer default,
-- simply run:
-- CREATE DATABASE taxibookingdb;
