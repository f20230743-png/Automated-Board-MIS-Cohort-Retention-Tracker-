-- ==============================================================================
-- Script: 01_init_db.sql
-- Description: Initializes the PostgreSQL database and Medallion schemas.
-- ==============================================================================

-- NOTE: You must run this first command independently, or connect to the default 
-- 'postgres' database before running it, as you cannot create a database while 
-- connected to it.
CREATE DATABASE enterprise_cohort_dw;

-- \c enterprise_cohort_dw; -- Use this command in psql to connect to the new DB

-- ==============================================================================
-- SCHEMA CREATION
-- ==============================================================================

-- 1. Bronze Layer: Raw, landing zone for transactional data
CREATE SCHEMA IF NOT EXISTS bronze;

-- 2. Silver Layer: Cleansed, filtered, and standardized data
CREATE SCHEMA IF NOT EXISTS silver;

-- 3. Gold Layer: Business-level aggregations, dimensional models, and metrics
CREATE SCHEMA IF NOT EXISTS gold;

-- 4. Audit Layer: Tracks data lineage, job runs, and row-level changes
CREATE SCHEMA IF NOT EXISTS audit;

-- ==============================================================================
-- PERMISSIONS (Local Development Defaults)
-- ==============================================================================
-- In a production environment, you would create specific roles (e.g., dbt_runner, 
-- bi_analyst) and grant restricted access. For this project, we ensure the default 
-- public role cannot arbitrarily write to our analytical schemas.

REVOKE CREATE ON SCHEMA bronze, silver, gold, audit FROM PUBLIC;