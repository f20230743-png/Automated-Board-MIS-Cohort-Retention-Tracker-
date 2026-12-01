-- ==============================================================================
-- Script: 02_mock_data_generator.sql
-- Layer: Bronze (Raw)
-- Description: Generates 3 years of synthetic SaaS business data.
-- ==============================================================================

-- Clear existing data for idempotency
TRUNCATE TABLE bronze.raw_payments, bronze.raw_subscriptions, bronze.raw_plans, bronze.raw_users;

-- ==============================================================================
-- 1. SEED SUBSCRIPTION PLANS
-- ==============================================================================
INSERT INTO bronze.raw_plans (id, plan_name, billing_cycle, price_cents)
VALUES 
    (uuid_generate_v4(), 'Basic', 'monthly', 999),      -- $9.99
    (uuid_generate_v4(), 'Pro', 'monthly', 2999),       -- $29.99
    (uuid_generate_v4(), 'Enterprise', 'yearly', 29900); -- $299.00

-- ==============================================================================
-- 2. SEED USERS (Generate 5,000 realistic users)
-- ==============================================================================
INSERT INTO bronze.raw_users (id, first_name, last_name, email, signup_date, is_active)
SELECT 
    uuid_generate_v4(),
    'FirstName_' || gs.id,
    'LastName_' || gs.id,
    'user_' || gs.id || '_' || left(md5(random()::text), 5) || '@example.com',
    -- Random signup date within the last 1095 days (3 years)
    CURRENT_TIMESTAMP - (random() * interval '1095 days'),
    -- 70% chance the user is still considered active in the system
    random() > 0.3 
FROM generate_series(1, 5000) AS gs(id);

-- ==============================================================================
-- 3. SEED SUBSCRIPTIONS (Assign plans to users)
-- ==============================================================================
-- Using a CTE to randomly assign one plan to each user
WITH UserPlans AS (
    SELECT 
        u.id AS user_id,
        u.signup_date AS start_date,
        p.id AS plan_id,
        -- Randomly decide if a subscription was canceled
        CASE WHEN random() > 0.75 THEN 'canceled' ELSE 'active' END AS status,
        -- If canceled, generate a random cancellation date after the start date
        random() AS cancel_factor
    FROM bronze.raw_users u
    CROSS JOIN LATERAL (
        SELECT id FROM bronze.raw_plans ORDER BY random() LIMIT 1
    ) p
)
INSERT INTO bronze.raw_subscriptions (id, user_id, plan_id, start_date, end_date, status)
SELECT 
    uuid_generate_v4(),
    user_id,
    plan_id,
    start_date,
    CASE 
        WHEN status = 'canceled' THEN start_date + (cancel_factor * interval '365 days')
        ELSE NULL 
    END AS end_date,
    status
FROM UserPlans;

-- ==============================================================================
-- 4. SEED PAYMENTS (Generate recurring payments for each subscription)
-- ==============================================================================
-- This is a complex Lateral Join to generate monthly payments for the duration 
-- of the subscription.
INSERT INTO bronze.raw_payments (id, subscription_id, user_id, amount_cents, payment_date, status)
SELECT 
    uuid_generate_v4(),
    s.id,
    s.user_id,
    p.price_cents,
    -- Generate a payment date for each billing cycle
    s.start_date + (generate_series(0, 
        EXTRACT(MONTH FROM COALESCE(s.end_date, CURRENT_TIMESTAMP)) - EXTRACT(MONTH FROM s.start_date) + 
        (EXTRACT(YEAR FROM COALESCE(s.end_date, CURRENT_TIMESTAMP)) - EXTRACT(YEAR FROM s.start_date)) * 12
    )::integer * interval '1 month') AS payment_date,
    -- 95% payment success rate
    CASE WHEN random() > 0.05 THEN 'success' ELSE 'failed' END AS status
FROM bronze.raw_subscriptions s
JOIN bronze.raw_plans p ON s.plan_id = p.id
WHERE p.billing_cycle = 'monthly';

-- Handle Yearly Enterprise Payments separately for simplicity
INSERT INTO bronze.raw_payments (id, subscription_id, user_id, amount_cents, payment_date, status)
SELECT 
    uuid_generate_v4(),
    s.id,
    s.user_id,
    p.price_cents,
    s.start_date + (generate_series(0, 
        EXTRACT(YEAR FROM COALESCE(s.end_date, CURRENT_TIMESTAMP)) - EXTRACT(YEAR FROM s.start_date)
    )::integer * interval '1 year') AS payment_date,
    CASE WHEN random() > 0.05 THEN 'success' ELSE 'failed' END AS status
FROM bronze.raw_subscriptions s
JOIN bronze.raw_plans p ON s.plan_id = p.id
WHERE p.billing_cycle = 'yearly';