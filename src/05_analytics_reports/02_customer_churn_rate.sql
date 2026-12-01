-- ==============================================================================
-- Script: 02_customer_churn_rate.sql
-- Layer: Analytics / Reporting
-- Description: Calculates the monthly customer churn rate based on the standard
-- B2B SaaS formula (Churned / Starting Pool).
-- ==============================================================================

CREATE OR REPLACE VIEW gold.monthly_churn_rate AS

-- 1. Month Boundaries: Get the exact start and end dates for every month
WITH month_boundaries AS (
    SELECT 
        year,
        month_number,
        MIN(full_date) AS month_start,
        MAX(full_date) AS month_end
    FROM gold.dim_dates
    WHERE full_date <= CURRENT_DATE -- Prevent projecting churn into the future
    GROUP BY year, month_number
),

-- 2. The Denominator: Pool of users active on the 1st day of the month
starting_customers AS (
    SELECT 
        mb.month_start,
        mb.month_end,
        COUNT(DISTINCT s.user_id) AS starting_customer_count
    FROM month_boundaries mb
    JOIN gold.fact_subscriptions s 
        ON s.start_date_utc <= mb.month_start
        -- The subscription was active at the exact start of the month
        AND (s.end_date_utc > mb.month_start OR s.end_date_utc IS NULL)
    GROUP BY mb.month_start, mb.month_end
),

-- 3. The Numerator: Users who canceled during this exact month
churned_customers AS (
    SELECT 
        mb.month_start,
        COUNT(DISTINCT s.user_id) AS churned_customer_count
    FROM month_boundaries mb
    JOIN gold.fact_subscriptions s
        -- The subscription strictly ended within this month's boundaries
        ON s.end_date_utc >= mb.month_start
        AND s.end_date_utc <= mb.month_end
    WHERE s.status = 'canceled'
    GROUP BY mb.month_start
)

-- 4. Final Calculation: Bring it together to calculate the percentage
SELECT 
    sc.month_start AS report_month,
    sc.starting_customer_count,
    COALESCE(cc.churned_customer_count, 0) AS churned_customer_count,
    -- Calculate percentage and round to 2 decimal places
    ROUND(
        (COALESCE(cc.churned_customer_count, 0)::NUMERIC / sc.starting_customer_count::NUMERIC) * 100.0, 
        2
    ) AS churn_rate_percentage
FROM starting_customers sc
LEFT JOIN churned_customers cc ON sc.month_start = cc.month_start
WHERE sc.starting_customer_count > 0 -- Prevent division by zero
ORDER BY sc.month_start DESC;