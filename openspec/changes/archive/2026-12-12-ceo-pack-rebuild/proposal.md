## Why
PRD 7. The CEO Monday dashboard shows two components in error (the gauge and a metric point at tabular reports) and most other tiles read "No data". A bank CEO cannot use it. Rebuild it around the questions a retail bank CEO asks on Monday, with 12 weeks of made-up history so every tile has a shape. Demo is 17 to 18 December.

## What Changes
- **Dashboard `CoinIT_CEO_Monday`, rebuilt** (same folder CoinIT Reports, same tab CEO Monday). Every component reads a Summary or Matrix report. Grouped in six bands:
  1. Headline strip: five numbers with arrows against last week (new accounts, approval rate, average days to approve, cost per approved account in ZAR, applications open over 3 days). Source: new simulated object `Weekly_KPI__c` (one row per KPI per week, arrow text is a formula field).
  2. Growth: approved this week and month versus target 15 a week (gauge), 12-week trend line, approvals by channel (stacked by week).
  3. Funnel: started, address done, tax done, submitted, approved (new formula `Lead.Funnel_Stage__c`); where people give up; mobile versus desktop (new `Lead.Device_Type__c`, blank on real applications and shown as "Not recorded").
  4. Speed: average and 90th percentile days to approve by week, open over 3 days (metric) and the ten oldest open applications with reference numbers (table).
  5. Cost: spend by channel, cost per approved account by channel; best and worst channel named in the tile footer, computed from the seed rules.
  6. Risk and customers: referrals by reason (ID mismatch, address mismatch, duplicate email), share needing manual review, consent coverage, KYC pass rate; investment-ready 14,000 of 100,000 (kept at 14.0 percent), first-month activation and early balances (new fields on `Seed_Customer_Base__c`).
- **Reports**: new or replaced Summary and Matrix reports in CoinIT Reports; the two tabular reports (Approved This Week, Open Over 3 Days) become Summary reports. Report types used are the existing `LeadList`, `Simulated_Campaign_Data`, `Simulated_Customer_Base` plus one new `Simulated_Weekly_KPI`.
- **New fields on Lead**: `Funnel_Stage__c` (formula), `Device_Type__c` (picklist Mobile/Desktop), `Referral_Reason__c` (picklist). Permission set `CoinIT_Bank_Demo` gets read access. Guest access is not changed.
- **Seed `CoinitCeoSeed`**: 12 weeks, six channels, seasonal bump in weeks 6 to 8, App as star channel, Influencer as underperformer (high cost, low approval), one bad week (week 9: simulated Home Affairs ID check outage; ID mismatch referrals and days to approve jump). Seeded story keeps 14.0 percent investment-ready and about 15 a week target. Same rules as before: Is Seed true, email `zzseed.`, rerunnable, only seed rows are removed, no real names or ID numbers. A new `scripts/10-remove-ceo-seed.apex` removes seed rows only.
- **validate.sh** gains a static check: every dashboard component that needs groupings has a source report that is Summary or Matrix with at least one grouping. A tabular source fails the script.
- **Proof**: headless Chrome screenshots of the CEO Monday tab at desktop and phone width in `docs/` (login through the sf CLI, no login link printed or saved); every tile described in `docs/test-report.md`; a 60 second CEO walkthrough in `docs/demo-script.md`. Any blank tile is fixed before the PR.
- Not changed: `sites/`, `networks/`, guest permissions, existing tests (none weakened). No deploy by this job; the supervisor deploys and runs the seed after merge. For screenshots, the job needs the new metadata live in the org: I will ask for the supervisor to deploy a branch build if the task rules allow, else screenshots are taken after the supervisor deploys from `dev`.

## Capabilities
### New Capabilities
- `ceo-report`: a CEO dashboard with 12 weeks of simulated history, every tile backed by a grouped report.

## Impact
Lead fields, `Weekly_KPI__c` object, `Seed_Customer_Base__c` fields, reports, dashboard, permission set, `CoinitCeoSeed` and its test, `scripts/validate.sh`, docs. Seed leads are only simulated.

## How you will check it
1. After deploy and the seed script, open CoinIT Back Office, tab CEO Monday. You see a five-number strip with arrows, then the bands growth, funnel, speed, cost, risk and customers. No tile says "No data" or shows an error.
2. Read the growth trend: 12 weeks, a bump in the middle, App leading, Influencer last. Cost by channel shows the best and worst named.
3. Find the dip in week 9. Risk tile shows ID mismatch referrals up and speed tile shows days to approve up, with the cause in the footer.
4. Submit a test application on the site, refresh the dashboard: it appears in the open-applications list and counts.
5. Open the phone-width screenshot in `docs/`: tiles stack and stay readable.
