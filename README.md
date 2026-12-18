# No Data Left Behind – DIRISA Student Datathon 2026

**Team:** Lesedi Kgwefane · Jedidiah Kanju · Shaylin Indurjeeth · Kaitlin Muruvan (University of the Witwatersrand)

🔗 **Dashboard:** [link]
📊 **Presentation:** `no_data_left_behind_presentation.pdf`

## The challenge
Set with Sasria: why do some student protests turn destructive, and how can students, SRCs, university management and Sasria reduce property damage without undermining the right to peaceful protest?

## What we did
- **Data cleaning:** joined 22 tables into one dataset of 25,000 protests at 26 universities (2011–2026)
- **Visualisation:** 12 figures covering timing, cost and what tips a protest into damage
- **Contagion test:** protests don't spread campus to campus; they rise together in national waves (fee announcements, funding delays, registration season)
- **Models:** three candidates per question, chosen on unseen test years
  - Early warning: Hawkes process (AUC 0.76)
  - Destructive protests: logistic regression (AUC 0.62), chosen over LightGBM because it is interpretable
  - Bayesian network for "what if" actions, capital-at-risk simulation, and a risk price per university
- **Key finding:** engaging students before a protest cut destructive protests from 26% to 18%
- **Output:** an early-warning dashboard (7–14 day risk per campus) and a stakeholder action plan where alerts trigger dialogue, not crackdowns

## MATLAB challenge
Telco loan-default prediction: logistic regression (AUC 0.75) plus profit-based lending rules under a R1m budget. See `MATLAB_loan_challenge/`.

## Files
| File | What it is |
|---|---|
| `No_Data_Left_Behind_notebook.ipynb` | Full analysis: cleaning, visuals, features, models |
| `no_data_left_behind_presentation.pdf` | Final presentation |
| `No_data_left_behind_brief.pdf` | Problem statement and proposed solution |
| `MATLAB_loan_challenge/` | MATLAB script and README |

## Data
Sasria SDC 2026 data package (**synthetic**), real protest episodes from public news reports, and Universities South Africa. All figures come from the challenge data, not real Sasria results.

## Tools
Python (pandas, scikit-learn, LightGBM), MATLAB, Google Colab
