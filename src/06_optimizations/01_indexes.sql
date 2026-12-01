-- ==============================================================================
-- Script: 01_indexes.sql
-- Layer: Optimization
-- Description: Advanced indexing strategies (BRIN, Partial, Composite) based on 
-- EXPLAIN ANALYZE query plans to reduce disk I/O and memory usage.
-- ==============================================================================

-- ==============================================================================
-- 1. BRIN INDEXES FOR TIME-SERIES DATA (Bronze Layer)
-- ==============================================================================
-- A standard B-Tree index on 100 million payment records will consume Gigabytes of RAM.
-- Because payments are inserted chronologically (append-only), a BRIN index is perfect.
-- It only stores the MIN and MAX date for every block of pages on disk, reducing 
-- the index size to a few Kilobytes while still providing massive read speedups.

CREATE INDEX IF NOT EXISTS idx_raw_payments_date_brin 
ON bronze.raw_payments USING BRIN (payment_date);

CREATE INDEX IF NOT EXISTS idx_raw_subscriptions_start_brin 
ON bronze.raw_subscriptions USING BRIN (start_date);

-- ==============================================================================
-- 2. PARTIAL B-TREE INDEX (Gold Layer)
-- ==============================================================================
-- Our MRR (Monthly Recurring Revenue) queries aggressively filter for active subscriptions.
-- Instead of indexing all 50 million historical subscriptions, we create an index 
-- that ONLY contains currently active ones. This saves immense disk space and 
-- ensures the index stays entirely in the CPU cache.

CREATE INDEX IF NOT EXISTS idx_fact_subs_active_only 
ON gold.fact_subscriptions (plan_id, start_date_key) 
WHERE status = 'active';

-- ==============================================================================
-- 3. COMPOSITE B-TREE INDEX (Gold Layer)
-- ==============================================================================
-- Our Churn Rate and Cohort queries use a "BETWEEN" logic, checking if a calendar 
-- month falls between a start_date and an end_date. By indexing both columns together, 
-- the query planner can resolve this boundary check completely in-memory.

CREATE INDEX IF NOT EXISTS idx_fact_subs_date_ranges 
ON gold.fact_subscriptions (start_date_utc, end_date_utc);

-- ==============================================================================
-- 4. UPDATE QUERY PLANNER STATISTICS
-- ==============================================================================
-- PostgreSQL relies on statistical histograms to decide whether to use an index 
-- or do a sequential scan. If we don't run ANALYZE after a massive bulk insert 
-- (like our mock data script), the optimizer will ignore our new indexes entirely.

ANALYZE bronze.raw_payments;
ANALYZE bronze.raw_subscriptions;
ANALYZE gold.fact_subscriptions;