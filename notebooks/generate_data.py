"""
Synthetic Loan Data Generator
Fintech Loan Default Early-Warning Analysis

Generates a 50,000-row unsecured personal loan book for an NBFC,
with two deliberately planted root causes for rising defaults:

1. New-to-credit expansion: share of Tier III/IV, thin-credit-history
   borrowers increases over the 20-month window.
2. Over-leveraging / loan stacking: borrowers holding multiple active
   loans elsewhere have meaningfully higher default probability,
   especially when combined with new-to-credit status.

Run: python generate_data.py
Output: ../data/loan_data_raw.csv
"""

import numpy as np
import pandas as pd
from datetime import datetime, timedelta
import random

# ---------------------------------------------------------------
# Config
# ---------------------------------------------------------------
N_ROWS = 50_000
START_DATE = datetime(2024, 11, 1)   # 20-month window
N_MONTHS = 20
SEED = 42

np.random.seed(SEED)
random.seed(SEED)

CITY_TIERS = ["Tier I", "Tier II", "Tier III", "Tier IV"]
EMPLOYMENT_TYPES = ["Salaried", "Self Employed", "Self-Employed"]  # inconsistent labels on purpose

# ---------------------------------------------------------------
# Step 1: Origination dates spread across 20 months
# ---------------------------------------------------------------
month_offsets = np.random.randint(0, N_MONTHS, size=N_ROWS)
day_offsets = np.random.randint(0, 28, size=N_ROWS)
origination_dates = [
    START_DATE + timedelta(days=int(m * 30 + d))
    for m, d in zip(month_offsets, day_offsets)
]
month_index = np.array(month_offsets)  # 0 to 19, used to drive time trends

# ---------------------------------------------------------------
# Step 2: City tier — probability shifts toward Tier III/IV over time
# (Root cause #1: new-to-credit expansion via Tier III/IV push)
# ---------------------------------------------------------------
city_tier = []
for m in month_index:
    progress = m / (N_MONTHS - 1)  # 0 -> 1 over the window
    # Early months: mostly Tier I/II. Later months: rising Tier III/IV share.
    p_tier1 = 0.40 - 0.20 * progress
    p_tier2 = 0.35 - 0.10 * progress
    p_tier3 = 0.15 + 0.15 * progress
    p_tier4 = 0.10 + 0.15 * progress
    probs = np.array([p_tier1, p_tier2, p_tier3, p_tier4])
    probs = probs / probs.sum()
    city_tier.append(np.random.choice(CITY_TIERS, p=probs))
city_tier = np.array(city_tier)

# ---------------------------------------------------------------
# Step 3: Credit history depth — thinner for Tier III/IV, and thinner
# in general as new-to-credit borrowers grow over time
# ---------------------------------------------------------------
credit_history_months = []
is_new_to_credit = []
for tier, m in zip(city_tier, month_index):
    progress = m / (N_MONTHS - 1)
    base_thin_prob = 0.15 + 0.35 * progress  # rises over time
    tier_bump = {"Tier I": -0.10, "Tier II": -0.05, "Tier III": 0.05, "Tier IV": 0.10}[tier]
    thin_prob = np.clip(base_thin_prob + tier_bump, 0.05, 0.85)

    new_to_credit = np.random.rand() < thin_prob
    is_new_to_credit.append(new_to_credit)
    if new_to_credit:
        credit_history_months.append(np.random.randint(0, 12))  # thin: under 1 yr
    else:
        credit_history_months.append(np.random.randint(12, 180))  # up to 15 yrs
credit_history_months = np.array(credit_history_months)
is_new_to_credit = np.array(is_new_to_credit)

# ---------------------------------------------------------------
# Step 4: Active loans elsewhere (loan stacking)
# (Root cause #2) — rises slightly over time too, simulating growing
# over-leverage across the portfolio
# ---------------------------------------------------------------
active_loans_elsewhere = []
for m in month_index:
    progress = m / (N_MONTHS - 1)
    lam = 0.6 + 1.2 * progress  # Poisson mean rises from 0.6 to 1.8
    active_loans_elsewhere.append(np.random.poisson(lam))
active_loans_elsewhere = np.clip(np.array(active_loans_elsewhere), 0, 6)

# ---------------------------------------------------------------
# Step 5: Income, employment type, loan amount, tenure
# ---------------------------------------------------------------
monthly_income = np.round(np.random.lognormal(mean=10.3, sigma=0.45, size=N_ROWS), -2)
monthly_income = np.clip(monthly_income, 12000, 250000)

employment_type = np.random.choice(
    EMPLOYMENT_TYPES, size=N_ROWS, p=[0.55, 0.30, 0.15]  # two labels for "self employed" on purpose
)

loan_amount = np.round(monthly_income * np.random.uniform(3, 12, size=N_ROWS), -3)
tenure_months = np.random.choice([12, 18, 24, 36, 48, 60], size=N_ROWS, p=[0.15, 0.15, 0.25, 0.25, 0.15, 0.05])

loan_to_income = loan_amount / (monthly_income * tenure_months)

# ---------------------------------------------------------------
# Step 6: Default probability — logistic function of both root causes
# plus normal risk factors, plus noise
# ---------------------------------------------------------------
def sigmoid(x):
    return 1 / (1 + np.exp(-x))

z = (
    -4.6
    + 1.4 * is_new_to_credit.astype(float)
    + 0.35 * active_loans_elsewhere
    + 0.9 * (is_new_to_credit.astype(float) * (active_loans_elsewhere >= 2).astype(float))  # compounding effect
    + 1.8 * loan_to_income
    + 0.15 * (employment_type != "Salaried").astype(float)
    - 0.01 * (credit_history_months / 12)
    + np.random.normal(0, 0.5, size=N_ROWS)  # noise
)
default_prob = sigmoid(z)
default_flag = (np.random.rand(N_ROWS) < default_prob).astype(int)

# ---------------------------------------------------------------
# Step 7: Assemble dataframe
# ---------------------------------------------------------------
df = pd.DataFrame({
    "loan_id": [f"LN{100000+i}" for i in range(N_ROWS)],
    "origination_date": origination_dates,
    "city_tier": city_tier,
    "credit_history_months": credit_history_months,
    "is_new_to_credit": is_new_to_credit,
    "active_loans_elsewhere": active_loans_elsewhere,
    "monthly_income": monthly_income,
    "employment_type": employment_type,
    "loan_amount": loan_amount,
    "tenure_months": tenure_months,
    "default_flag": default_flag,
})

# ---------------------------------------------------------------
# Step 8: Inject realistic messiness
# ---------------------------------------------------------------
# 3% missing income
missing_idx = df.sample(frac=0.03, random_state=SEED).index
df.loc[missing_idx, "monthly_income"] = np.nan

# ~0.3% duplicate loan_ids (simulate data entry duplication)
dup_rows = df.sample(frac=0.003, random_state=SEED + 1)
df = pd.concat([df, dup_rows], ignore_index=True)

# Shuffle rows so duplicates/messiness aren't clustered at the end
df = df.sample(frac=1, random_state=SEED).reset_index(drop=True)

# ---------------------------------------------------------------
# Step 9: Save
# ---------------------------------------------------------------
output_path = "../data/loan_data_raw.csv"
df.to_csv(output_path, index=False)

print(f"Generated {len(df)} rows (including duplicates) -> {output_path}")
print(f"Overall default rate: {df['default_flag'].mean():.2%}")
print(f"Default rate, new-to-credit: {df[df.is_new_to_credit]['default_flag'].mean():.2%}")
print(f"Default rate, established credit: {df[~df.is_new_to_credit]['default_flag'].mean():.2%}")
print(f"Default rate, 2+ active loans elsewhere: {df[df.active_loans_elsewhere>=2]['default_flag'].mean():.2%}")
