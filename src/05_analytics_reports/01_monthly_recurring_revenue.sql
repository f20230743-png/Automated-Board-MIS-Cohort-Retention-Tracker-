-- ==============================================================================
-- Script: 01_monthly_recurring_revenue.sql
-- Layer: Analytics / Reporting
-- Description: Calculates Monthly Recurring Revenue (MRR) movements using 
-- Window Functions and a Date Spine.
-- ==============================================================================

CREATE OR REPLACE VIEW gold.mrr_movements AS

-- 1. Date Spine: Get the last day of every month to measure active subscriptions
WITH month_ends AS (
    SELECT DISTINCT 
        year, 
        month_number, 
        full_date AS report_date
    FROM gold.dim_dates
    WHERE is_last_day_of_month = true
),

-- 2. Active MRR per User: Cross-reference users active at the end of each month
active_mrr AS (
    SELECT 
        me.report_date,
        s.user_id,
        SUM(p.price_dollars) AS mrr
    FROM month_ends me
    JOIN gold.fact_subscriptions s 
        ON s.start_date_utc <= me.report_date
        -- User is active if the sub hasn't ended, OR it ended AFTER this month's report date
        AND (s.end_date_utc > me.report_date OR s.end_date_utc IS NULL)
    JOIN gold.dim_plans p ON s.plan_id = p.plan_id
    WHERE s.status IN ('active', 'past_due')
    GROUP BY me.report_date, s.user_id
),

-- 3. Window Functions: Fetch the previous month's MRR for each user
revenue_lag AS (
    SELECT 
        report_date,
        user_id,
        mrr AS current_mrr,
        LAG(mrr) OVER (PARTITION BY user_id ORDER BY report_date) AS previous_mrr,
        LAG(report_date) OVER (PARTITION BY user_id ORDER BY report_date) AS previous_report_date
    FROM active_mrr
),

-- 4. Categorization: Define the MRR movement types
mrr_categorized AS (
    SELECT 
        report_date,
        user_id,
        current_mrr,
        COALESCE(previous_mrr, 0.00) AS previous_mrr,
        (current_mrr - COALESCE(previous_mrr, 0.00)) AS mrr_delta,
        CASE
            -- First time seeing revenue for this user (or returning after a long gap)
            WHEN previous_mrr IS NULL THEN '1. New MRR'
            -- Revenue increased (e.g., upgraded from Basic to Pro)
            WHEN current_mrr > previous_mrr THEN '2. Expansion MRR'
            -- Revenue decreased (e.g., downgraded from Pro to Basic)
            WHEN current_mrr < previous_mrr THEN '3. Contraction MRR'
            -- Revenue stayed exactly the same
            ELSE '4. Retained MRR'
        END AS movement_category
    FROM revenue_lag
)

-- 5. Final Aggregation: Sum it up for the executive dashboard
SELECT 
    report_date,
    movement_category,
    COUNT(DISTINCT user_id) AS user_count,
    SUM(current_mrr) AS total_mrr_recognized,
    SUM(mrr_delta) AS net_mrr_change
FROM mrr_categorized
GROUP BY report_date, movement_category
ORDER BY report_date DESC, movement_category ASC;