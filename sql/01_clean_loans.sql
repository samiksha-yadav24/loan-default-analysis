-- ============================================================
-- Loan Data Cleaning Script
-- Fintech Loan Default Early-Warning Analysis
-- Database: LoanDefaultAnalysis | Table: loans_data_raw
-- ============================================================

-- ------------------------------------------------------------
-- STEP 1: Data Profiling — check row count and schema
-- (Always done first, before assuming anything about the data)
-- ------------------------------------------------------------
SELECT COUNT(*) AS total_rows FROM loans_data_raw;

SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'loans_data_raw';

SELECT TOP 1000 *
FROM loans_data_raw
-- ------------------------------------------------------------
-- STEP 2: Check for missing values in monthly_income
-- COUNT(*) counts all rows; COUNT(column) skips NULLs.
-- The difference between them = number of missing values.
-- ------------------------------------------------------------
SELECT COUNT(*) - COUNT(monthly_income) AS null_income_count
FROM loans_data_raw;

-- ------------------------------------------------------------
-- STEP 3: Check employment_type for inconsistent labels
-- Found: 'Salaried', 'Self Employed', and 'Self-Employed' —
-- the last two are the same category, entered inconsistently.
-- ------------------------------------------------------------
SELECT employment_type, COUNT(*) AS record_count
FROM loans_data_raw
GROUP BY employment_type;

-- Fix: standardize both variants into one consistent label
UPDATE loans_data_raw
SET employment_type = 'Self-Employed'
WHERE employment_type = 'Self Employed';

-- Verify the fix — should now show only 2 distinct labels
SELECT employment_type, COUNT(*) AS record_count
FROM loans_data_raw
GROUP BY employment_type;

-- ------------------------------------------------------------
-- STEP 4: Check for duplicate loan_id values
-- loan_id should be unique (one row per loan). If total_rows
-- differs from unique_loan_ids, duplicates exist.
-- ------------------------------------------------------------
SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT loan_id) AS unique_loan_ids
FROM loans_data_raw;

-- Identify which loan_ids are duplicated
SELECT loan_id, COUNT(*) AS times_appeared
FROM loans_data_raw
GROUP BY loan_id
HAVING COUNT(*) > 1
ORDER BY times_appeared DESC;

-- Preview exactly which rows would be removed before deleting
-- (ROW_NUMBER numbers each duplicate group; rn > 1 = extra copy)
SELECT loan_id, origination_date,
       ROW_NUMBER() OVER (PARTITION BY loan_id ORDER BY origination_date) AS rn
FROM loans_data_raw
WHERE loan_id IN (
    SELECT loan_id FROM loans_data_raw GROUP BY loan_id HAVING COUNT(*) > 1
)
ORDER BY loan_id;

-- Fix: remove duplicate rows, keeping only the first occurrence (rn = 1)
WITH duplicates_ranked AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY loan_id ORDER BY origination_date) AS rn
    FROM loans_data_raw
)
DELETE FROM duplicates_ranked
WHERE rn > 1;

-- Verify — should now show total_rows = unique_loan_ids = 50,000
SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT loan_id) AS unique_loan_ids
FROM loans_data_raw;

-- ------------------------------------------------------------
-- STEP 5: Handle missing monthly_income values
-- First flag which rows were missing, BEFORE filling them in,
-- so the imputation is transparent and auditable later.
-- ------------------------------------------------------------
ALTER TABLE loans_data_raw ADD income_was_missing BIT;

UPDATE loans_data_raw
SET income_was_missing = CASE WHEN monthly_income IS NULL THEN 1 ELSE 0 END;

-- Verify the flag was applied correctly
SELECT income_was_missing, COUNT(*) AS record_count
FROM loans_data_raw
GROUP BY income_was_missing;

-- Check the median income by employment_type before imputing
SELECT DISTINCT employment_type,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY monthly_income) OVER (PARTITION BY employment_type) AS median_income
FROM loans_data_raw
WHERE monthly_income IS NOT NULL;

-- Fix: impute missing income with the median income for that
-- borrower's employment_type (not a single overall median)
UPDATE l
SET l.monthly_income = sub.median_income
FROM loans_data_raw AS l
JOIN (
    SELECT DISTINCT employment_type,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY monthly_income) OVER (PARTITION BY employment_type) AS median_income
    FROM loans_data_raw
    WHERE monthly_income IS NOT NULL
) AS sub ON l.employment_type = sub.employment_type
WHERE l.monthly_income IS NULL;

-- Verify — should show 0 remaining nulls
SELECT COUNT(*) AS remaining_nulls
FROM loans_data_raw
WHERE monthly_income IS NULL;

-- ------------------------------------------------------------
-- STEP 6: Final verification — all cleaning checks together
-- ------------------------------------------------------------
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT loan_id) AS unique_loan_ids,
    SUM(CASE WHEN monthly_income IS NULL THEN 1 ELSE 0 END) AS remaining_nulls,
    (SELECT COUNT(DISTINCT employment_type) FROM loans_data_raw) AS distinct_employment_labels
FROM loans_data_raw;

-- Expected result: total_rows = 50000, unique_loan_ids = 50000,
-- remaining_nulls = 0, distinct_employment_labels = 2