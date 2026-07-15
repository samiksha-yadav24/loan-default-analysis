
# Fintech Loan Default Early-Warning Analysis

## Business Problem
Over the past year, the company's unsecured personal loan portfolio has seen a rising default rate. Two factors are suspected. First, the company's push into Tier III and Tier IV cities to expand financial inclusion has brought in a wave of new-to-credit borrowers with thin credit histories and less predictable repayment behavior. Second, many borrowers appear to be using new personal loans to pay off existing EMIs — a "loan stacking" pattern that, in the absence of collateral, allows non-payment to cascade quickly across multiple credit lines once a borrower falls behind.

The Credit Risk team has asked for an investigation into which of these factors — or which combination — is driving the default spike, so that underwriting policy can be adjusted before losses grow further.

**Sector:** NBFC — unsecured personal loans
**Requested by:** Credit Risk team

## Root Causes Under Investigation
1. **New-to-credit expansion** — rising share of borrowers from Tier III/IV cities with thin or no prior credit history
2. **Over-leveraging / loan stacking** — borrowers holding multiple active loans across lenders, using new credit to service existing EMIs, with no collateral buffer to absorb missed payments

## Objective
1. Identify which segment — by city tier, credit history depth, and/or number of active loans — is driving the recent rise in defaults
2. Determine whether new-to-credit expansion, over-leveraging, or their combination is the larger contributor
3. Recommend an underwriting change (e.g. stricter checks for new-to-credit Tier III/IV applicants, or a debt exposure cap accounting for existing loans across lenders) and quantify its trade-off — reduced losses vs. rejected good applicants

## Tech Stack
- **Python** (pandas, numpy, Faker) — synthetic data generation
- **DuckDB** — SQL warehouse layer for cleaning and querying
- **Python** (pandas, matplotlib/seaborn) — exploratory analysis
- **Power BI** — dashboard / segment visualization
- **GitHub** — version control and portfolio hosting

## Repo Structure
```
/data          -> raw and cleaned datasets
/sql           -> cleaning and aggregation queries
/notebooks     -> EDA and analysis notebooks
/dashboard     -> Power BI file / exported visuals
README.md      -> this file
```

## Project Stages
- [x] Stage 0 — Setup (repo, environment)
- [x] Stage 1 — Problem definition
- [ ] Stage 2 — Synthetic data generation
- [ ] Stage 3 — Data cleaning (SQL)
- [ ] Stage 4 — Exploratory analysis
- [ ] Stage 5 — Root cause & recommendation
- [ ] Stage 6 — Dashboard build
- [ ] Stage 7 — Write-up & packaging
- [ ] Stage 8 — Review & polish

## Findings & Recommendation
_(To be completed once analysis is finished — this section will lead with the answer, before any technical detail, per hiring-manager-first framing.)_
