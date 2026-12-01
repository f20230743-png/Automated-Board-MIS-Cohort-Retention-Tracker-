-- ==============================================================================
-- Script: 01_ddl_raw_tables.sql
-- Layer: Bronze (Raw)
-- Description: Schema definitions for raw source data. This mimics a typical 
-- SaaS application's transactional database structure.
-- ==============================================================================

-- 0. Clean slate: Drop tables if they exist to ensure idempotency.
-- CASCADE ensures that any dependent objects (though none exist yet) are also dropped.
DROP TABLE IF EXISTS bronze.raw_payments CASCADE;
DROP TABLE IF EXISTS bronze.raw_subscriptions CASCADE;
DROP TABLE IF EXISTS bronze.raw_plans CASCADE;
DROP TABLE IF EXISTS bronze.raw_users CASCADE;

-- ==============================================================================
-- 1. RAW USERS
-- ==============================================================================
CREATE TABLE bronze.raw_users (
    id UUID PRIMARY KEY,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    email VARCHAR(255),
    signup_date TIMESTAMP,
    is_active BOOLEAN,
    -- Metadata column: Crucial for tracking when data arrived in the DW
    _extracted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP 
);

-- ==============================================================================
-- 2. RAW PLANS
-- ==============================================================================
CREATE TABLE bronze.raw_plans (
    id UUID PRIMARY KEY,
    plan_name VARCHAR(50),
    billing_cycle VARCHAR(20),     -- e.g., 'monthly', 'yearly'
    price_cents INTEGER,           -- Industry standard: Avoid floating point math for currency
    _extracted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ==============================================================================
-- 3. RAW SUBSCRIPTIONS
-- ==============================================================================
CREATE TABLE bronze.raw_subscriptions (
    id UUID PRIMARY KEY,
    user_id UUID,                  -- Relates to raw_users.id
    plan_id UUID,                  -- Relates to raw_plans.id
    start_date TIMESTAMP,
    end_date TIMESTAMP,            -- NULL if the subscription is still active
    status VARCHAR(30),            -- e.g., 'active', 'canceled', 'past_due'
    _extracted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ==============================================================================
-- 4. RAW PAYMENTS
-- ==============================================================================
CREATE TABLE bronze.raw_payments (
    id UUID PRIMARY KEY,
    subscription_id UUID,          -- Relates to raw_subscriptions.id
    user_id UUID,
    amount_cents INTEGER,          
    payment_date TIMESTAMP,
    status VARCHAR(30),            -- e.g., 'success', 'failed', 'refunded'
    _extracted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);