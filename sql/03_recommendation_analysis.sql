-- ============================================================
-- Recommendation & Trade-Off Analysis
-- Fintech Loan Default Early-Warning Analysis
-- Database: LoanDefaultAnalysis | Table: loans_data_raw (cleaned)
-- ============================================================

-- ------------------------------------------------------------
-- STEP 1: Split the highest-risk segment into good vs. bad loans
-- (New-to-credit borrowers with 2+ active loans elsewhere)
-- This shows the cost of a blanket rejection policy.
-- ------------------------------------------------------------
SELECT
    default_flag,
    COUNT(*) AS total_loans,
    SUM(loan_amount) AS total_loan_value
FROM loans_data_raw
WHERE is_new_to_credit = 1 AND active_loans_elsewhere >= 2
GROUP BY default_flag;
-- Finding: 4,019 good loans (Rs 97.7 cr) vs 2,012 defaults (Rs 51.1 cr).
-- A full rejection of this segment turns away ~Rs 1.91 of good business
-- for every Rs 1 of default prevented.

-- ------------------------------------------------------------
-- STEP 2: Test a softer alternative — does default rate vary by loan
-- amount WITHIN this risky segment? (Could support a loan-amount cap
-- instead of an outright rejection.)
-- ------------------------------------------------------------
SELECT
    CASE
        WHEN loan_amount < 200000 THEN 'Under 2L'
        WHEN loan_amount < 500000 THEN '2L - 5L'
        ELSE '5L+'
    END AS loan_amount_band,
    COUNT(*) AS total_loans,
    SUM(CAST(default_flag AS INT)) AS total_defaults,
    CAST(SUM(CAST(default_flag AS INT)) AS FLOAT) / COUNT(*) AS default_rate
FROM loans_data_raw
WHERE is_new_to_credit = 1 AND active_loans_elsewhere >= 2
GROUP BY CASE
    WHEN loan_amount < 200000 THEN 'Under 2L'
    WHEN loan_amount < 500000 THEN '2L - 5L'
    ELSE '5L+'
END
ORDER BY loan_amount_band;
-- Finding: default rate climbs mildly across bands (31.9% -> 34.3% -> 37.0%)
-- — a real but modest trend, much weaker than the 2+ loans threshold.

-- ------------------------------------------------------------
-- STEP 3: Quantify the trade-off of a loan-amount cap policy
-- (Defaulted value by band, within the risky segment)
-- ------------------------------------------------------------
SELECT
    CASE
        WHEN loan_amount < 200000 THEN 'Under 2L'
        WHEN loan_amount < 500000 THEN '2L - 5L'
        ELSE '5L+'
    END AS loan_amount_band,
    COUNT(*) AS total_loans,
    SUM(CASE WHEN default_flag = 1 THEN loan_amount ELSE 0 END) AS defaulted_value
FROM loans_data_raw
WHERE is_new_to_credit = 1 AND active_loans_elsewhere >= 2
GROUP BY CASE
    WHEN loan_amount < 200000 THEN 'Under 2L'
    WHEN loan_amount < 500000 THEN '2L - 5L'
    ELSE '5L+'
END
ORDER BY loan_amount_band;

-- Good (non-defaulted) value by band, to complete the trade-off picture
SELECT
    CASE
        WHEN loan_amount < 200000 THEN 'Under 2L'
        WHEN loan_amount < 500000 THEN '2L - 5L'
        ELSE '5L+'
    END AS loan_amount_band,
    COUNT(*) AS total_loans,
    SUM(loan_amount) AS total_loan_value,
    SUM(CASE WHEN default_flag = 0 THEN loan_amount ELSE 0 END) AS good_loan_value
FROM loans_data_raw
WHERE is_new_to_credit = 1 AND active_loans_elsewhere >= 2
GROUP BY CASE
    WHEN loan_amount < 200000 THEN 'Under 2L'
    WHEN loan_amount < 500000 THEN '2L - 5L'
    ELSE '5L+'
END
ORDER BY loan_amount_band;

-- ------------------------------------------------------------
-- CONCLUSION
-- ------------------------------------------------------------
-- Capping this segment at "Under 2L only" would prevent Rs 39.4 cr in
-- defaults, but turn away Rs 72.9 cr in good business — a ratio of
-- Rs 1.85 lost per Rs 1 prevented, nearly identical to a full rejection
-- (Rs 1.91 per Rs 1). Loan amount alone is NOT a strong enough lever
-- to justify a targeted cap policy.
--
-- RECOMMENDATION:
-- Introduce mandatory enhanced income verification (e.g. bank statement
-- review, co-applicant requirement) specifically for new-to-credit
-- borrowers holding 2+ active loans elsewhere, rather than an outright
-- rejection or loan-amount cap — both of which sacrifice ~Rs 2 of good
-- business for every Rs 1 of default prevented. This targets the segment
-- driving ~49% of portfolio losses without that blanket trade-off, and
-- is recommended as a controlled pilot before considering harder cutoffs.
