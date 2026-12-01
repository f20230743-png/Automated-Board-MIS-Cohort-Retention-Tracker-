# Enterprise Customer Churn & Cohort Data Warehouse

![PostgreSQL](https://img.shields.io/badge/PostgreSQL-316192?style=for-the-badge&logo=postgresql&logoColor=white)
![Data Architecture](https://img.shields.io/badge/Architecture-Medallion-blue?style=for-the-badge)
![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)

## 📌 Business Problem
For SaaS companies, tracking Monthly Recurring Revenue (MRR) and Cohort Retention using raw transactional data is computationally expensive and error-prone. This project builds a fully automated, highly optimized SQL Data Warehouse to calculate financial metrics and predict churn, isolating heavy analytical workloads from the production application database.

## 🏗️ Architecture & Pipeline
This project implements the **Medallion Architecture** using pure PostgreSQL:
- **Bronze (Raw):** Unaltered ingestion of application data (Users, Subscriptions, Payments). Includes a custom SQL generator leveraging `generate_series` and `LATERAL` joins to simulate 3 years (100,000+ rows) of realistic SaaS transactions.
- **Silver (Cleansed):** Data standardization, handling of NULL values, timezone normalization to UTC, and PII masking using cryptographic hashing (`pgcrypto`).
- **Gold (Aggregated):** Kimball Star Schema dimensional modeling. Features materialized views, a dynamic Date Dimension (Calendar spine), and concurrent orchestration procedures.

### Key Features
- **MRR Engine:** Calculates New, Expansion, Contraction, and Retained Revenue using advanced Window Functions (`LAG`).
- **Cohort Retention Matrix:** Pivots temporal data natively in SQL using the `tablefunc` extension to generate a 12-month retention heatmap.
- **Audit System:** PL/pgSQL triggers and JSONB serialization to track historical data mutations and prepare for Slowly Changing Dimensions (SCD Type 2).
- **Optimized Compute:** Leverages Block Range Indexes (BRIN) for time-series log data and Partial B-Tree indexes for active subscriptions, reducing query execution time significantly.

## 🚀 Installation & Execution

### Prerequisites
- PostgreSQL 14 or higher
- `psql` command-line tool or a SQL IDE (DBeaver, VS Code)

### Step-by-Step Setup

**1. Clone the repository:**
```bash
git clone [https://github.com/yourusername/sql-cohort-warehouse.git](https://github.com/yourusername/sql-cohort-warehouse.git)
cd sql-cohort-warehouse 
```
**2. Initialize the physical database and schemas:**
```bash
Note: Run this while connected to your default postgres database.

Bash
psql -U postgres -f 01_setup/01_init_db.sql
```
**3. Execute the Data Pipeline:**
```bash
Note: Order is strictly enforced to maintain referential integrity. Run these commands sequentially against the newly created enterprise_cohort_dw database.

Bash
# Setup Extensions
psql -U postgres -d enterprise_cohort_dw -f 01_setup/02_extensions.sql
# Phase 1: Bronze Layer (Raw DDL and Mock Data Generation)
psql -U postgres -d enterprise_cohort_dw -f 02_bronze_layer/01_ddl_raw_tables.sql
psql -U postgres -d enterprise_cohort_dw -f 02_bronze_layer/02_mock_data_generator.sql

# Phase 2: Silver Layer (Cleansing and Audit Triggers)
psql -U postgres -d enterprise_cohort_dw -f 03_silver_layer/01_views_cleaned.sql
psql -U postgres -d enterprise_cohort_dw -f 03_silver_layer/02_triggers_audit.sql

# Phase 3: Gold Layer (Star Schema Dimensions and Facts)
psql -U postgres -d enterprise_cohort_dw -f 04_gold_layer/01_dim_dates.sql
psql -U postgres -d enterprise_cohort_dw -f 04_gold_layer/02_dim_users_and_plans.sql
psql -U postgres -d enterprise_cohort_dw -f 04_gold_layer/03_fact_tables.sql

# Phase 4: Analytics (MRR, Churn, Cohorts)
psql -U postgres -d enterprise_cohort_dw -f 05_analytics_reports/01_monthly_recurring_revenue.sql
psql -U postgres -d enterprise_cohort_dw -f 05_analytics_reports/02_customer_churn_rate.sql
psql -U postgres -d enterprise_cohort_dw -f 05_analytics_reports/03_cohort_retention_matrix.sql

# Phase 5: Optimization & Orchestration
psql -U postgres -d enterprise_cohort_dw -f 06_optimizations/01_indexes.sql
psql -U postgres -d enterprise_cohort_dw -f 06_optimizations/02_materialized_views.sql
```
**4. Run Pipeline Orchestrator (Simulating a Cron Job):**
```bash
To refresh all Materialized Views concurrently with zero downtime, execute the stored procedure:
psql -U postgres -d enterprise_cohort_dw -c "CALL gold.refresh_analytical_pipeline();"
```
