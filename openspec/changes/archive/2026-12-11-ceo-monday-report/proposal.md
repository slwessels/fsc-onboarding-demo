## Why
PRD 6. The CEO, CMO and COO each get a different story from sales, finance and marketing. One report and one dashboard should show real application data next to simulated campaign data, so all three read the same numbers.

## What Changes
- New object `Campaign_Result__c` ("Simulated marketing campaign data"): made-up rows per channel (Email, SMS, App, Web, Influencer, Agent network) per week for 10 weeks: impressions, clicks, sign-ups started, spend in rand.
- New object `Seed_Customer_Base__c` ("Simulated customer base"): per channel, customers and customers holding an investment product. Seeded to 100,000 customers and 14,000 holders, so investment-ready reads 14.0 percent (the CEO guessed 12).
- New Lead fields: `Source_Channel__c` (picklist, same six channels), `Is_Seed__c`, `Started_On__c` (the day the application started; set by the page, back-dated for seed rows) and formula `Days_To_Decision__c`.
- `coinitOpenAccount` reads `?channel=` and passes it to `CoinitApplicationController.start`. Apex accepts only the six listed names (case-insensitive) and otherwise stores "Web". The Lead is still created `as system`; guest permissions are not changed and nothing is read back.
- New Apex `CoinitCeoSeed` and `scripts/9-seed-ceo-report.apex`: made-up Leads (email prefix `zzseed.`, `Is_Seed__c` true) and linked Application Forms across 10 weeks, with campaign and customer base rows. Targets: about 7.5 days average to approval and falling, small rise in the share finished within 3 days, lower cost per approved account on App and Agent network than on Influencer, modest growth. Running it again replaces only seed rows.
- Reports in folder `CoinIT Reports`, all with "simulated demo data" in the title: the funnel and days by channel and week (Leads, seed filter on), campaign spend by channel, the consent panel, the investment-ready computation. A joined report is used if the org accepts it in a check-only deploy; if not, the dashboard joins the reports and says so.
- Dashboard `CoinIT_CEO_Monday` (runs as the viewer): One number for Monday (approved this week against target, "sales and finance both read this report"), funnel with drop-off, days to approve and share open over 3 days, cost per approved by channel, investment-ready with its sum shown, consent share and latest consent time. Every tile names its source and says simulated demo data.
- Tab "CEO Monday" in `CoinIT_Back_Office` (a custom tab for the dashboard).
- Permission set `CoinIT_Bank_Demo` gets read on the new objects and fields. Guest access is unchanged.
- Docs: `docs/demo-urls.md`, a CEO Monday section in `docs/demo-script.md`, with a "what to say" line per CEO, CMO, COO, CRO and CTO, and a README line.
- Seed rows need the owner or supervisor to run the seed script after deploy. This job does not deploy.

## Capabilities
### New Capabilities
- `ceo-report`: one dashboard that joins real application data and simulated campaign data.

## Impact
New objects and fields, `CoinitApplicationController`, `coinitOpenAccount`, `CoinitCeoSeed` and tests, reports, dashboard, tab, back-office app, permission set, docs. Not touched: `sites/`, `networks/`, guest permissions, tests of other classes.

## How you will check it
1. After deploy and running the seed script, open CoinIT Back Office, tab CEO Monday. You see tiles for One number, funnel, days to approve, cost per approved by channel and consent, each marked simulated demo data. Investment-ready shows about 14 percent with the sum beside it.
2. Open the Leads report behind a tile and turn the seed filter off: only real test applications remain and the numbers change.
3. Open `/open-account?channel=Email` on the site and submit an application. Refresh the dashboard: the Email row grows by one.
4. Read each tile's footer: it says either "application data" or "simulated campaign data".
