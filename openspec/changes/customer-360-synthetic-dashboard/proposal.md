## Why
Panel on 22 Dec 2026 wants a customer 360 view. Cost-to-income is a placeholder until phase one connects the finance data. No customer 360 dashboard and no cost-to-income tile existed (checked in the repo and the org, run 0418f682), so the owner chose option (c): a new small dashboard.

## What Changes
- New dashboard `CoinIT_Customer_360`, title "Customer 360 (synthetic)", folder CoinIT Reports, three tiles side by side:
  1. Cost-to-income ratio, % by week (line). Header "Illustrative (synthetic data only)". Data: new `CoinitCustomer360Seed` writes 12 made-up `Weekly_KPI__c` rows, KPI "Cost-to-income % (illustrative)". Scripts 14 (seed) and 15 (remove).
  2. Products held per customer, by channel (bar). Why: depth of relationship is the core customer 360 measure. Data already in the org: simulated customer base, formula (customers + investment customers) / customers.
  3. Ready to invest, not yet investing, by channel (bar). Why: it is the next-best-action list behind the Ready to invest tab. Data already in the org: customers minus investment customers.
- `scripts/refresh-ceo-dashboard.sh` takes `DASHBOARD=` to refresh this dashboard too (default unchanged). README and docs/demo-urls.md.
- Not changed: CEO Monday, CoinIT Pipeline, the CEO seed, permission sets, `sites/`, `networks/`, guest access.

## Impact
New: 1 dashboard, 3 reports, 1 Apex class + test, 2 scripts. No real data. Seed deletes only its own KPI rows; CEO reports filter by KPI name, so CEO Monday does not move.

## How you will check it
Owner-approved check (no org-wide Apex tests while run 8490cb5b runs): `scripts/check-dashboards.py` plus a dry-run deploy of the new files with `CoinitCustomer360Seed_Test`. After deploy: run script 14, refresh, open the dashboard; tile 1 ends at 55.0, tile 2 shows 1.14 overall, tile 3 shows 86,000 in total.
