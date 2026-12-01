-- ==============================================================================
-- Script: 03_fact_tables.sql
-- Layer: Gold (Star Schema Facts)
-- Description: Creates Materialized Views for the transactional fact tables.
-- ==============================================================================

-- ==============================================================================
-- 1. SUBSCRIPTION FACTS
-- ==============================================================================
DROP MATERIALIZED VIEW IF EXISTS gold.fact_subscriptions CASCADE;

CREATE MATERIALIZED VIEW gold.fact_subscriptions AS
SELECT 
    subscription_id,
    user_id,
    plan_id,
    start_date_utc,
    end_date_utc,
    status,
    subscription_duration_days,
    -- Surrogate Keys for Date Dimension Joins
    TO_CHAR(start_date_utc, 'YYYYMMDD')::INT AS start_date_key,
    -- Handle NULL end dates (active subscriptions) safely for integer keys
    CASE 
        WHEN end_date_utc IS NOT NULL THEN TO_CHAR(end_date_utc, 'YYYYMMDD')::INT 
        ELSE NULL 
    END AS end_date_key
FROM silver.cleaned_subscriptions;

-- Unique index required for REFRESH MATERIALIZED VIEW CONCURRENTLY
CREATE UNIQUE INDEX idx_fact_subs_id ON gold.fact_subscriptions(subscription_id);

-- Index the foreign keys to speed up Star Schema joins
CREATE INDEX idx_fact_subs_user_id ON gold.fact_subscriptions(user_id);
CREATE INDEX idx_fact_subs_plan_id ON gold.fact_subscriptions(plan_id);
CREATE INDEX idx_fact_subs_start_key ON gold.fact_subscriptions(start_date_key);


-- ==============================================================================
-- 2. PAYMENT FACTS
-- ==============================================================================
DROP MATERIALIZED VIEW IF EXISTS gold.fact_payments CASCADE;

CREATE MATERIALIZED VIEW gold.fact_payments AS
SELECT 
    payment_id,
    subscription_id,
    user_id,
    amount_cents,
    amount_dollars,
    payment_date_utc,
    status,
    -- Surrogate Key for Date Dimension Join
    TO_CHAR(payment_date_utc, 'YYYYMMDD')::INT AS payment_date_key
FROM silver.cleaned_payments;

-- Unique index for concurrent refreshes
CREATE UNIQUE INDEX idx_fact_pay_id ON gold.fact_payments(payment_id);

-- Index the foreign keys for Star Schema joins
CREATE INDEX idx_fact_pay_sub_id ON gold.fact_payments(subscription_id);
CREATE INDEX idx_fact_pay_user_id ON gold.fact_payments(user_id);
CREATE INDEX idx_fact_pay_date_key ON gold.fact_payments(payment_date_key);