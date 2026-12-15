## Why
The panel demo step "one view and readiness to invest" uses a Salesforce generic demo. We want it on CoinIT's own made-up data: one screen that lists approved customers who have not started investing, longest-waiting first.

## What Changes
- **Form: a custom tab with one Lightning page, not a list view or report.** A list view cannot work out "days since approval", join to open Cases or to investment accounts, or show a flag. A report cannot sort or flag like that either, and reads small on a projector. One small Lightning Web Component (`coinitReadyToInvest`) on an App Page tab reads well at large type and is the simplest that does the job.
- New tab "Ready to invest" in the CoinIT Onboarding app. Three big tiles (ready, with an open issue, longest wait in days) above a table, longest wait first: Name, Application reference (CI-...), Approved date, Days since approval, Last activity, Service issue.
- Rules (Apex `CoinitReadyToInvest`, read-only, `with sharing`, user mode):
  - Ready = a person account with an Application Form at Stage Approved (with a completion date) and no active Investment Account (a Financial Account of type Investment Account, not Closed, owned by that person).
  - Service issue = an open Case on that person account, other than the site's own "CoinIT demo investment request" Cases. The row shows a red flag "Resolve first" and the case number.
  - Last activity = two new fields on the person account, Last Activity At and Last Activity Channel (App or Web). Blank shows "None held". Nothing fills them yet except the seed; wiring a real app or web visit feed is out of scope.
- Seed `CoinitReadySeed` plus `scripts/11-seed-ready-to-invest.apex` and `scripts/12-remove-ready-to-invest.apex`. Nine made-up customers (email `zzdemo.ready.NN@example.com`, names marked Demo): 7 ready (2 of them with an open issue, one has only a closed Case, two have no last activity), 1 already investing (must not show), 1 not yet approved (must not show). Expected on screen: 7 ready, 2 with an issue, longest wait 41 days. Dates are set relative to today, so the day counts stay the same on every run.
- Re-runnable: seed deletes and rebuilds only person accounts with the prefix `zzdemo.ready.` and what hangs off them (forms, Cases, financial accounts). It stops if a target is not in that prefix. It never touches AF-00000965, CI-2026-510400 (AF-00000966), Thandi Demo, any `zzseed.` row or any Lead.
- Permission set `CoinIT_Bank_Demo`: class access, the two account fields, tab visible.

Not in scope: login, the public site, `sites/`, `networks/`, any guest access. Mock rule: the screen says the customers are made-up demo data.

## Capabilities
### New Capabilities
- `ready-to-invest-view`: one view of approved customers not yet investing, with wait time, last activity and an open-issue flag.

## Impact
New: 1 LWC, 1 Apex class + test, seed class + test, 2 account fields, 1 tab, 1 flexipage, 2 scripts. Edits: app CoinIT Onboarding (adds the tab), permission set CoinIT_Bank_Demo, README, docs/demo-urls.md. No Lead, no CEO dashboard and no report change: the seed makes no Leads, so CEO Monday numbers do not move.
This job cannot deploy or seed the org (CLAUDE.md). After merge the supervisor runs `factory deploy coinit`, then the seed script. Until then the tab is not in the org.

## How you will check it
1. After the supervisor deploys and runs the seed, open CoinIT Onboarding and click the tab "Ready to invest" (path `/lightning/n/Ready_To_Invest`). You see three tiles: Ready 7, With open issue 2, Longest wait 41 days.
2. The table lists 7 customers, oldest approval first. Each row shows name, CI reference, approved date, days since approval, last activity (for example "App, 3 days ago" or "None held") and, for two rows, a red "Resolve first" flag with the case number.
3. The customer who already invests and the customer whose application is not approved are not in the list.
4. Run the seed script again: the screen shows the same 7, 2 and 41. Run the remove script: the screen shows 0 ready.
