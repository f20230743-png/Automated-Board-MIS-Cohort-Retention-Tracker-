-- ==============================================================================
-- Script: 02_extensions.sql
-- Description: Enables required PostgreSQL extensions for the Data Warehouse.
-- Note: Ensure you are connected to 'enterprise_cohort_dw' before running.
-- ==============================================================================

-- 1. uuid-ossp: Required for generating UUIDv4 standard identifiers.
-- We will use this heavily in our mock data generator to simulate real application IDs.
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" SCHEMA public;

-- 2. pgcrypto: Provides cryptographic functions.
-- Industry standard for hashing/masking PII (like email addresses) when moving 
-- data from the Bronze (raw) layer to the Silver (cleansed) layer to maintain GDPR compliance.
CREATE EXTENSION IF NOT EXISTS "pgcrypto" SCHEMA public;

-- 3. tablefunc: Provides the 'crosstab' function.
-- This is the secret weapon for cohort analysis. It allows us to pivot row data 
-- (Month 1, Month 2, Month 3) into columnar formats natively in SQL.
CREATE EXTENSION IF NOT EXISTS "tablefunc" SCHEMA public;