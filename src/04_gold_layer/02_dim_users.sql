-- ==============================================================================
-- Script: 02_dim_users_and_plans.sql
-- Layer: Gold (Star Schema Dimensions)
-- Description: Creates Materialized Views for core business entities.
-- ==============================================================================

-- 1. PLAN DIMENSION
-- We drop if exists to allow idempotency. CASCADE handles dependent objects.
DROP MATERIALIZED VIEW IF EXISTS gold.dim_plans CASCADE;

CREATE MATERIALIZED VIEW gold.dim_plans AS
SELECT 
    plan_id,
    plan_name,
    billing_cycle,
    price_cents,
    price_dollars
FROM silver.cleaned_plans;

-- Crucial: A unique index is required to refresh materialized views concurrently
CREATE UNIQUE INDEX idx_dim_plans_plan_id ON gold.dim_plans(plan_id);


-- 2. USER DIMENSION
DROP MATERIALIZED VIEW IF EXISTS gold.dim_users CASCADE;

CREATE MATERIALIZED VIEW gold.dim_users AS
SELECT 
    user_id,
    first_name,
    last_name,
    email_hash,       -- PII is masked, safe for analysts
    signup_date_utc,
    is_active,
    -- Convert the timestamp to an integer key (YYYYMMDD) to join with dim_dates
    TO_CHAR(signup_date_utc, 'YYYYMMDD')::INT AS signup_date_key
FROM silver.cleaned_users;

-- Indexes for performance
CREATE UNIQUE INDEX idx_dim_users_user_id ON gold.dim_users(user_id);
CREATE INDEX idx_dim_users_signup_date ON gold.dim_users(signup_date_key);