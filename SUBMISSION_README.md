# Challenge 1: Loan Offer Model

## How to run
Open this folder in MATLAB and run `challenge1_submission.m` (requires the Statistics and Machine Learning Toolbox). It reads `train.csv` and `test.csv` from `Challenge_1_datasets/` and writes `submission.csv` (`customer_id`, `p_i`, `L_i`, `n_i`) to the current folder.

## Preprocessing (Lesedi & Siya)
The data has 10,000 training customers (18.9% default rate) and 2,000 test customers, with no missing values, negatives, or duplicate IDs, and matching distributions across files (KS p > 0.45). Default rises most with late payments (10.5% with none, 25% with one, 48% with two), days since last payment (15% to 26%), complaints, tenure under 6 months (25% vs ~17%), and prepaid status (20.1% vs 17.0%), while raw spend and balance have little direct effect.

Twelve features are built per customer, with all parameters fitted on `train.csv` only:
* **Cleaned columns:** `log(1 + x)` of spend and balance (skew 1.9 and 2.8); raw tenure, days since last payment, and complaints; late payments capped at 4; postpaid as 0/1.
* **Ratios and flags:** balance-to-spend ratio, late payments per month of tenure (up to 12), any late payment, over 60 days since payment, and tenure of 6 months or less.

Continuous columns are clipped to the training 1st to 99th percentiles and standardised. In 5-fold validation, these features beat the raw columns (AUC 0.748 vs 0.739; log loss 0.421 vs 0.427).

## Model and validation (Shaylin & Kaitlin)
A binomial logistic regression (`fitglm`) is fitted on all 10,000 training rows. On a 20% holdout of the raw columns, LogitBoost trees ranked no better (AUC 0.720 vs 0.721) and severely under-predicted default (mean 0.094 vs actual 0.189); recalibrated and blended trees also trailed logistic regression on 5-fold profit.

In 5-fold out-of-fold validation on `train.csv`, the model achieves AUC 0.748 (+/- 0.011), Brier score 0.132, log loss 0.421, and expected calibration error (ECE) 0.005. Mean predicted probability is 0.1887 vs an actual 0.1888, and among lendable customers (`p < 0.2143`, n = 6,945), predicted default is 10.90% vs an actual 10.86%.

## Decision rules and allocation (JD & Atlehang)
From `Expected profit = L * (0.15 * n/12 - 0.7 * p) - 30` (brief section 7), three rules follow:
* **Maximum loan or nothing:** Profit is linear in `L`, so offers use `L_i = min(2 * monthly_arpu, R10,000)`, rounded down to whole rands.
* **Always 12 months:** For equal `L` and `p`, 12 months beats 6 months by `0.075 * L`, so `n_i = 12`.
* **Positive profit only:** Offers require `p < (0.15 - 30/L) / 0.7` (~0.21 for large loans; loans of R200 or less never cover the R30 fee). `p_i` is still reported for every customer.

Because profitable offers exceed the R1,000,000 pool, offers are ranked by expected profit per rand and funded in full while they fit, skipping any that exceed the remaining balance and using any leftover >= R100 on one profitable smaller loan. Final result: 778 offers, R999,898 lent (R102 unused), and R68,465.75 expected profit. Since no offer earns more than R0.15 per rand, the unused R102 limits any better allocation to at most about R15 more.