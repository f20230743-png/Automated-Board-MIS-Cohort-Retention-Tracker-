-- ==============================================================================
-- Script: 01_views_cleaned.sql
-- Layer: Silver (Cleansed)
-- Description: Creates cleansing and standardization views over Bronze data.
-- ==============================================================================

-- ==============================================================================
-- 1. CLEANSED USERS
-- ==============================================================================
CREATE OR REPLACE VIEW silver.cleaned_users AS
SELECT 
    id AS user_id,
    -- Capitalize the first letter of names for standardized reporting
    INITCAP(TRIM(first_name)) AS first_name,
    INITCAP(TRIM(last_name)) AS last_name,
    -- PII MASKING: Hash the email address using SHA-256. 
    -- Analysts can group by this hash to track a unique user without seeing the real email.
    encode(digest(LOWER(TRIM(email)), 'sha256'), 'hex') AS email_hash,
    -- Explicitly cast timestamps to UTC to avoid server timezone discrepancies
    signup_date AT TIME ZONE 'UTC' AS signup_date_utc,
    COALESCE(is_active, false) AS is_active,
    _extracted_at
FROM bronze.raw_users;

-- ==============================================================================
-- 2. CLEANSED PLANS
-- ==============================================================================
CREATE OR REPLACE VIEW silver.cleaned_plans AS
SELECT 
    id AS plan_id,
    UPPER(TRIM(plan_name)) AS plan_name,
    LOWER(TRIM(billing_cycle)) AS billing_cycle,
    price_cents,
    -- Convenience column: Convert cents to dollars for easier BI tool consumption,
    -- but keep price_cents for accurate aggregations.
    (price_cents / 100.0)::NUMERIC(10, 2) AS price_dollars,
    _extracted_at
FROM bronze.raw_plans;

-- ==============================================================================
-- 3. CLEANSED SUBSCRIPTIONS
-- ==============================================================================
CREATE OR REPLACE VIEW silver.cleaned_subscriptions AS
SELECT 
    id AS subscription_id,
    user_id,
    plan_id,
    start_date AT TIME ZONE 'UTC' AS start_date_utc,
    end_date AT TIME ZONE 'UTC' AS end_date_utc,
    -- Standardize statuses to lower case to prevent 'Active' vs 'active' mismatch
    LOWER(TRIM(status)) AS status,
    -- Derived business logic: Calculate the lifespan of a canceled subscription in days
    CASE 
        WHEN LOWER(TRIM(status)) = 'canceled' AND end_date IS NOT NULL 
        THEN EXTRACT(DAY FROM (end_date - start_date))
        ELSE NULL 
    END AS subscription_duration_days,
    _extracted_at
FROM bronze.raw_subscriptions;

-- ==============================================================================
-- 4. CLEANSED PAYMENTS
-- ==============================================================================
CREATE OR REPLACE VIEW silver.cleaned_payments AS
SELECT 
    id AS payment_id,
    subscription_id,
    user_id,
    amount_cents,
    (amount_cents / 100.0)::NUMERIC(10, 2) AS amount_dollars,
    payment_date AT TIME ZONE 'UTC' AS payment_date_utc,
    LOWER(TRIM(status)) AS status,
    _extracted_at
FROM bronze.raw_payments
-- Filter out impossible data: payments cannot happen in the future
WHERE payment_date <= CURRENT_TIMESTAMP;