-- ==============================================================================
-- Script: 01_data_quality_tests.sql
-- Layer: Testing
-- Description: A suite of Data Quality assertions. 
-- PASS CONDITION: Every single query in this file MUST return 0 rows.
-- ==============================================================================

-- ==============================================================================
-- TEST 1: UNIQUENESS (Gold Layer)
-- ==============================================================================
-- Fails if any user appears more than once in the dimension table (Fan-out bug)
SELECT user_id, COUNT(*)
FROM gold.dim_users
GROUP BY user_id
HAVING COUNT(*) > 1;

-- ==============================================================================
-- TEST 2: REFERENTIAL INTEGRITY (Silver to Gold)
-- ==============================================================================
-- Fails if a payment exists in the fact table without a matching subscription
SELECT p.payment_id, p.subscription_id
FROM gold.fact_payments p
LEFT JOIN gold.fact_subscriptions s ON p.subscription_id = s.subscription_id
WHERE s.subscription_id IS NULL;

-- ==============================================================================
-- TEST 3: BUSINESS LOGIC INVARIANTS (Edge Cases)
-- ==============================================================================
-- Fails if a subscription ends before it starts
SELECT subscription_id, start_date_utc, end_date_utc
FROM gold.fact_subscriptions
WHERE end_date_utc < start_date_utc;

-- Fails if MRR ever drops below zero (Impossible business state)
SELECT report_date, user_id, current_mrr
FROM gold.mrr_movements
WHERE current_mrr < 0;

-- ==============================================================================
-- TEST 4: FINANCIAL RECONCILIATION (Integration Test)
-- ==============================================================================
-- Fails if the total money entering Bronze does not match the total money in Gold.
-- We must account for the future payments we actively filtered out in the Silver layer.
WITH bronze_totals AS (
    SELECT SUM(amount_cents) AS total_cents 
    FROM bronze.raw_payments 
    WHERE payment_date <= CURRENT_TIMESTAMP
),
gold_totals AS (
    SELECT SUM(amount_cents) AS total_cents 
    FROM gold.fact_payments
)
SELECT 
    b.total_cents AS bronze_revenue, 
    g.total_cents AS gold_revenue,
    (b.total_cents - g.total_cents) AS variance
FROM bronze_totals b
CROSS JOIN gold_totals g
WHERE b.total_cents != g.total_cents;

-- ==============================================================================
-- TEST 5: ACCEPTED VALUES (Negative Testing)
-- ==============================================================================
-- Fails if upstream engineers introduce a new status (e.g., 'paused') that our 
-- pipeline is not designed to handle yet.
SELECT subscription_id, status
FROM gold.fact_subscriptions
WHERE status NOT IN ('active', 'canceled', 'past_due');