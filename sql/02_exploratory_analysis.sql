-- ============================================================
-- Exploratory Analysis
-- Fintech Loan Default Early-Warning Analysis
-- Database: LoanDefaultAnalysis | Table: loans_data_raw (cleaned)
-- ============================================================

-- ------------------------------------------------------------
-- CHECK 1: Is the overall default rate actually rising over time?
-- (Confirms the premise of the business problem before digging deeper)
-- ------------------------------------------------------------
SELECT
    YEAR(origination_date) AS loan_year,
    MONTH(origination_date) AS loan_month,
    COUNT(*) AS total_loans,
    SUM(CAST(default_flag AS INT)) AS total_defaults,
    CAST(SUM(CAST(default_flag AS INT)) AS FLOAT) / COUNT(*) AS default_rate
FROM loans_data_raw
GROUP BY YEAR(origination_date), MONTH(origination_date)
ORDER BY loan_year, loan_month;
-- Finding: default rate rose steadily from ~12% to ~14.5% over the 20-month window.

-- ------------------------------------------------------------
-- CHECK 2: Root Cause #1 — is new-to-credit status actually riskier?
-- ------------------------------------------------------------
SELECT
    is_new_to_credit,
    COUNT(*) AS total_loans,
    SUM(CAST(default_flag AS INT)) AS total_defaults,
    CAST(SUM(CAST(default_flag AS INT)) AS FLOAT) / COUNT(*) AS default_rate
FROM loans_data_raw
GROUP BY is_new_to_credit;
-- Finding: established borrowers default at 3.1%; new-to-credit borrowers at 19.0%
-- — roughly 6x higher risk.

-- ------------------------------------------------------------
-- CHECK 3: Is the share of new-to-credit borrowers growing over time?
-- (Confirms the Tier III/IV expansion is changing the portfolio mix)
-- ------------------------------------------------------------
SELECT
    YEAR(origination_date) AS loan_year,
    MONTH(origination_date) AS loan_month,
    COUNT(*) AS total_loans,
    SUM(CAST(is_new_to_credit AS INT)) AS new_to_credit_loans,
    CAST(SUM(CAST(is_new_to_credit AS INT)) AS FLOAT) / COUNT(*) AS new_to_credit_share
FROM loans_data_raw
GROUP BY YEAR(origination_date), MONTH(origination_date)
ORDER BY loan_year, loan_month;
-- Finding: new-to-credit share grew from ~12% to ~49% of all loans over the window.

-- ------------------------------------------------------------
-- CHECK 4: Root Cause #2 — does default rate climb with loan stacking?
-- ------------------------------------------------------------
SELECT
    active_loans_elsewhere,
    COUNT(*) AS total_loans,
    SUM(CAST(default_flag AS INT)) AS total_defaults,
    CAST(SUM(CAST(default_flag AS INT)) AS FLOAT) / COUNT(*) AS default_rate
FROM loans_data_raw
GROUP BY active_loans_elsewhere
ORDER BY active_loans_elsewhere;
-- Finding: default rate climbs with each additional active loan elsewhere,
-- with a sharp inflection at 2+ loans (5.3% -> 12.6%).

-- ------------------------------------------------------------
-- CHECK 5: Do the two root causes compound when combined?
-- (The key test — does risk simply add up, or multiply?)
-- ------------------------------------------------------------
SELECT
    is_new_to_credit,
    CASE WHEN active_loans_elsewhere >= 2 THEN '2+' ELSE '0-1' END AS stacking_group,
    COUNT(*) AS total_loans,
    SUM(CAST(default_flag AS INT)) AS total_defaults,
    CAST(SUM(CAST(default_flag AS INT)) AS FLOAT) / COUNT(*) AS default_rate
FROM loans_data_raw
GROUP BY is_new_to_credit, CASE WHEN active_loans_elsewhere >= 2 THEN '2+' ELSE '0-1' END
ORDER BY is_new_to_credit, stacking_group;
-- Finding: established + low-stacking = 2.3% (baseline).
-- New-to-credit alone: +7.6 pts. Stacking alone: +2.6 pts.
-- Simple addition would predict ~12.5%. Actual combined rate: 33.36%.
-- This confirms a compounding effect, not a simple additive one.

-- ------------------------------------------------------------
-- CHECK 6: Quantify business impact — value at risk in the worst segment
-- ------------------------------------------------------------
SELECT
    is_new_to_credit,
    CASE WHEN active_loans_elsewhere >= 2 THEN '2+' ELSE '0-1' END AS stacking_group,
    COUNT(*) AS total_loans,
    SUM(loan_amount) AS total_disbursed,
    SUM(CASE WHEN default_flag = 1 THEN loan_amount ELSE 0 END) AS total_defaulted_amount
FROM loans_data_raw
GROUP BY is_new_to_credit, CASE WHEN active_loans_elsewhere >= 2 THEN '2+' ELSE '0-1' END
ORDER BY is_new_to_credit, stacking_group;

-- Total portfolio default value, for context
SELECT
    SUM(CASE WHEN default_flag = 1 THEN loan_amount ELSE 0 END) AS total_portfolio_defaulted_amount
FROM loans_data_raw;
-- Finding: the new-to-credit + 2+ loans segment (12% of portfolio, 6,031 loans)
-- accounts for ~49% of ALL default losses (Rs 51.1 crore of Rs 104.4 crore total).
