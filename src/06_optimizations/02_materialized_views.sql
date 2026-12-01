-- ==============================================================================
-- Script: 02_materialized_views.sql
-- Layer: Optimization / Orchestration
-- Description: Caches executive reports and builds a PL/pgSQL stored procedure 
-- to orchestrate the dependency graph during automated refreshes.
-- ==============================================================================

-- ==============================================================================
-- 1. CACHE THE ANALYTICAL VIEWS
-- ==============================================================================
-- We create physical tables (Materialized Views) that select from our dynamic views.
-- This separates the complex logic (in the view) from the caching layer (the MV).

CREATE MATERIALIZED VIEW IF NOT EXISTS gold.mv_mrr_movements AS 
SELECT * FROM gold.mrr_movements;

CREATE MATERIALIZED VIEW IF NOT EXISTS gold.mv_monthly_churn_rate AS 
SELECT * FROM gold.monthly_churn_rate;

CREATE MATERIALIZED VIEW IF NOT EXISTS gold.mv_cohort_retention AS 
SELECT * FROM gold.cohort_retention_matrix;

-- ==============================================================================
-- 2. CREATE UNIQUE INDEXES (Mandatory for Zero-Downtime Refreshes)
-- ==============================================================================
-- Without a unique index, PostgreSQL must lock the entire table during a refresh,
-- causing dashboards to timeout. 'CONCURRENTLY' requires a unique constraint.

CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_mrr_date_cat 
ON gold.mv_mrr_movements(report_date, movement_category);

CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_churn_month 
ON gold.mv_monthly_churn_rate(report_month);

CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_cohort_month 
ON gold.mv_cohort_retention(cohort_month);

-- ==============================================================================
-- 3. THE PIPELINE ORCHESTRATOR (Stored Procedure)
-- ==============================================================================
-- This procedure acts as our internal pipeline runner. Tools like Apache Airflow 
-- or a simple cron job will call this single function nightly to update the warehouse.

CREATE OR REPLACE PROCEDURE gold.refresh_analytical_pipeline()
LANGUAGE plpgsql
AS $$
BEGIN
    -- 1. Log start of pipeline
    RAISE NOTICE 'Starting concurrent refresh of the Enterprise Data Warehouse...';
    
    -- 2. Refresh core Dimensions (Independent)
    RAISE NOTICE 'Refreshing Dimensions...';
    REFRESH MATERIALIZED VIEW CONCURRENTLY gold.dim_plans;
    REFRESH MATERIALIZED VIEW CONCURRENTLY gold.dim_users;
    
    -- 3. Refresh Facts (Depends on Dimensions and Bronze data)
    RAISE NOTICE 'Refreshing Facts...';
    REFRESH MATERIALIZED VIEW CONCURRENTLY gold.fact_subscriptions;
    REFRESH MATERIALIZED VIEW CONCURRENTLY gold.fact_payments;
    
    -- 4. Refresh Executive Reports (Depends on Facts)
    RAISE NOTICE 'Refreshing Executive Reports...';
    REFRESH MATERIALIZED VIEW CONCURRENTLY gold.mv_mrr_movements;
    REFRESH MATERIALIZED VIEW CONCURRENTLY gold.mv_monthly_churn_rate;
    REFRESH MATERIALIZED VIEW CONCURRENTLY gold.mv_cohort_retention;
    
    -- 5. Log completion
    RAISE NOTICE 'Data Warehouse refresh completed successfully.';
END;
$$;