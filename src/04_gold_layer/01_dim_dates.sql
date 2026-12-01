-- ==============================================================================
-- Script: 01_dim_dates.sql
-- Layer: Gold (Star Schema Dimension)
-- Description: Creates and populates the master Date Dimension table.
-- ==============================================================================

-- 1. Create the physical dimension table
CREATE TABLE IF NOT EXISTS gold.dim_dates (
    date_key INT PRIMARY KEY,             -- Surrogate key (e.g., 20240115)
    full_date DATE NOT NULL UNIQUE,       -- The actual date (e.g., 2024-01-15)
    day_of_week INT,                      -- 1 (Monday) to 7 (Sunday)
    day_name VARCHAR(15),                 -- 'Monday', 'Tuesday'
    day_of_month INT,                     -- 1 to 31
    month_number INT,                     -- 1 to 12
    month_name VARCHAR(15),               -- 'January', 'February'
    quarter INT,                          -- 1 to 4
    year INT,                             -- e.g., 2024
    is_weekend BOOLEAN,                   -- True if Saturday or Sunday
    is_last_day_of_month BOOLEAN          -- True if 31st (or 28th/29th/30th)
);

-- 2. Populate the table dynamically using generate_series
-- We generate dates covering our mock data range (and into the future)
INSERT INTO gold.dim_dates
SELECT
    TO_CHAR(d, 'YYYYMMDD')::INT AS date_key,
    d::DATE AS full_date,
    EXTRACT(ISODOW FROM d) AS day_of_week,
    TRIM(TO_CHAR(d, 'Day')) AS day_name,
    EXTRACT(DAY FROM d) AS day_of_month,
    EXTRACT(MONTH FROM d) AS month_number,
    TRIM(TO_CHAR(d, 'Month')) AS month_name,
    EXTRACT(QUARTER FROM d) AS quarter,
    EXTRACT(YEAR FROM d) AS year,
    -- Business logic for weekends
    CASE WHEN EXTRACT(ISODOW FROM d) IN (6, 7) THEN true ELSE false END AS is_weekend,
    -- Complex logic to determine if this date is the last day of its month
    CASE 
        WHEN d::DATE = (DATE_TRUNC('month', d) + INTERVAL '1 month' - INTERVAL '1 day')::DATE 
        THEN true 
        ELSE false 
    END AS is_last_day_of_month
FROM generate_series(
    '2022-01-01'::DATE, 
    '2030-12-31'::DATE, 
    '1 day'::interval
) AS d
-- Idempotent insert: If the date_key already exists, do nothing
ON CONFLICT (date_key) DO NOTHING;

-- 3. Create indexes for fast filtering
CREATE INDEX IF NOT EXISTS idx_dim_dates_ym ON gold.dim_dates(year, month_number);