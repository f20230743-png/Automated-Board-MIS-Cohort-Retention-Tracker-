-- ==============================================================================
-- Script: 03_cohort_retention_matrix.sql
-- Layer: Analytics / Reporting
-- Description: Generates a 12-month cohort retention matrix using the crosstab 
-- function to pivot time-series row data into columns.
-- ==============================================================================

CREATE OR REPLACE VIEW gold.cohort_retention_matrix AS
-- The crosstab function takes two SQL strings as arguments:
-- 1. The data query (returns row_name, category, value)
-- 2. The category query (defines the columns to pivot into)
SELECT * FROM crosstab(
    $$
    WITH user_cohort AS (
        -- Step 1: Find the absolute first month a user became a customer
        SELECT 
            user_id, 
            DATE_TRUNC('month', MIN(start_date_utc))::DATE AS cohort_month
        FROM gold.fact_subscriptions
        GROUP BY user_id
    ),
    cohort_sizes AS (
        -- Step 2: Count how many users started in each cohort month
        SELECT 
            cohort_month, 
            COUNT(DISTINCT user_id) AS cohort_size
        FROM user_cohort
        GROUP BY cohort_month
    ),
    activity_by_month AS (
        -- Step 3: Map every month a user was active by joining against the date spine
        SELECT DISTINCT 
            u.user_id,
            u.cohort_month,
            DATE_TRUNC('month', d.full_date)::DATE AS activity_month
        FROM user_cohort u
        JOIN gold.fact_subscriptions s ON u.user_id = s.user_id
        JOIN gold.dim_dates d 
            -- The date spine must overlap the subscription's active window
            ON d.full_date >= DATE_TRUNC('month', s.start_date_utc)
            AND d.full_date <= COALESCE(s.end_date_utc, CURRENT_DATE)
    ),
    retention_data AS (
        -- Step 4: Calculate the month offset and count retained users
        SELECT 
            a.cohort_month,
            -- Formula to find the difference in months between two dates
            ((EXTRACT(YEAR FROM a.activity_month) - EXTRACT(YEAR FROM a.cohort_month)) * 12 + 
             (EXTRACT(MONTH FROM a.activity_month) - EXTRACT(MONTH FROM a.cohort_month)))::INT AS month_offset,
            COUNT(DISTINCT a.user_id) AS retained_users
        FROM activity_by_month a
        GROUP BY a.cohort_month, month_offset
    )
    -- Step 5: Final data payload fed to the crosstab function
    SELECT 
        TO_CHAR(r.cohort_month, 'YYYY-MM') AS cohort_month,
        r.month_offset,
        ROUND((r.retained_users::NUMERIC / s.cohort_size::NUMERIC) * 100.0, 2) AS retention_pct
    FROM retention_data r
    JOIN cohort_sizes s ON r.cohort_month = s.cohort_month
    WHERE r.month_offset BETWEEN 0 AND 12
    ORDER BY r.cohort_month DESC, r.month_offset ASC;
    $$,
    
    -- Category query: Define the 13 columns we want (Month 0 through Month 12)
    $$ SELECT generate_series(0, 12) $$

-- Define the output schema of the crosstab function
) AS (
    cohort_month TEXT,
    month_0 NUMERIC, month_1 NUMERIC, month_2 NUMERIC, month_3 NUMERIC, month_4 NUMERIC,
    month_5 NUMERIC, month_6 NUMERIC, month_7 NUMERIC, month_8 NUMERIC, month_9 NUMERIC,
    month_10 NUMERIC, month_11 NUMERIC, month_12 NUMERIC
);