-- ==============================================================================
-- Script: 02_triggers_audit.sql
-- Layer: Audit / Silver
-- Description: Creates generic trigger functions to log row-level mutations.
-- ==============================================================================

-- ==============================================================================
-- 1. CREATE CENTRALIZED AUDIT LOG TABLE
-- ==============================================================================
CREATE TABLE IF NOT EXISTS audit.table_changes (
    audit_id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    schema_name VARCHAR(50) NOT NULL,
    table_name VARCHAR(50) NOT NULL,
    operation VARCHAR(10) NOT NULL,      -- 'INSERT', 'UPDATE', 'DELETE'
    old_data JSONB,                      -- Snapshot before the change
    new_data JSONB,                      -- Snapshot after the change
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    db_user VARCHAR(50) DEFAULT CURRENT_USER
);

-- Index the audit table for faster querying by table name and date
CREATE INDEX IF NOT EXISTS idx_audit_table_name ON audit.table_changes(table_name);
CREATE INDEX IF NOT EXISTS idx_audit_changed_at ON audit.table_changes(changed_at);

-- ==============================================================================
-- 2. CREATE GENERIC TRIGGER FUNCTION (PL/pgSQL)
-- ==============================================================================
-- This function dynamically reads the table it is attached to and casts 
-- the PostgreSQL row record into a JSONB document.
CREATE OR REPLACE FUNCTION audit.log_table_change()
RETURNS TRIGGER AS $$
BEGIN
    IF (TG_OP = 'DELETE') THEN
        INSERT INTO audit.table_changes (schema_name, table_name, operation, old_data)
        VALUES (TG_TABLE_SCHEMA::text, TG_TABLE_NAME::text, TG_OP, row_to_json(OLD)::jsonb);
        RETURN OLD;
        
    ELSIF (TG_OP = 'UPDATE') THEN
        -- Optimization: Only log if data actually changed
        IF (OLD IS DISTINCT FROM NEW) THEN
            INSERT INTO audit.table_changes (schema_name, table_name, operation, old_data, new_data)
            VALUES (TG_TABLE_SCHEMA::text, TG_TABLE_NAME::text, TG_OP, row_to_json(OLD)::jsonb, row_to_json(NEW)::jsonb);
        END IF;
        RETURN NEW;
        
    ELSIF (TG_OP = 'INSERT') THEN
        INSERT INTO audit.table_changes (schema_name, table_name, operation, new_data)
        VALUES (TG_TABLE_SCHEMA::text, TG_TABLE_NAME::text, TG_OP, row_to_json(NEW)::jsonb);
        RETURN NEW;
    END IF;
    
    RETURN NULL; -- Fallback
END;
$$ LANGUAGE plpgsql;

-- ==============================================================================
-- 3. APPLY TRIGGERS TO TARGET TABLES
-- ==============================================================================
-- Example: We heavily monitor the 'raw_plans' table. If a business user changes 
-- the price of the 'Pro' plan, we must log exactly when that happened to build 
-- Slowly Changing Dimensions (SCD Type 2) later.

DROP TRIGGER IF EXISTS trg_audit_raw_plans ON bronze.raw_plans;
CREATE TRIGGER trg_audit_raw_plans
AFTER INSERT OR UPDATE OR DELETE ON bronze.raw_plans
FOR EACH ROW EXECUTE FUNCTION audit.log_table_change();

-- Example: Monitor subscriptions for unexpected historical deletions
DROP TRIGGER IF EXISTS trg_audit_raw_subscriptions ON bronze.raw_subscriptions;
CREATE TRIGGER trg_audit_raw_subscriptions
AFTER UPDATE OR DELETE ON bronze.raw_subscriptions
FOR EACH ROW EXECUTE FUNCTION audit.log_table_change();