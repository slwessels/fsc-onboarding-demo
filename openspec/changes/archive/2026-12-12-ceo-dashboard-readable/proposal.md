## Why
The supervisor reviewed the deployed CEO Monday dashboard (428ce6c). Five faults remain.
1. Headline tile titles are cut ("New a...", "Applic...") and the change row shows bare numbers (0, 4, 17, -17, -6).
2. Three windows disagree. The 7-day gauge reads 28 (days -7 to today, read from the org with a read-only query). The headline reads 18 (days -7 to -1). The weekly bar reads 16 (a calendar week).
3. KYC pass rate reads about 50 percent. Cause: the report averages every submitted row, including 85 "In progress" rows that count as zero. The seed has 176 approved, 14 declined, 42 under review, so even the true rate is 76 percent.
4. The mobile-versus-desktop chart has cut axis labels (M..., D..., 1...).
5. The WhatsApp consent donut shows no true/false names or percentages.

## What Changes
- **Headline strip.** Same 10 tiles, same reports. Titles of 10 characters or fewer: Approved, Started, Approval %, Days to OK, Cost/acct. The change row says "vs last wk" and a plain label, with a percent sign. Long footers on the tiles are cut to "Simulated". Checked at 1500 and 390 px wide.
- **One window.** "Last 7 days" means the 7 days ending yesterday (day -7 to day -1), the same rows as the headline. A new Lead formula `Decision_Days_Ago__c` drives the gauge filter (1 to 7). `Decision_Week__c` and `Started_Week__c` group by the same rolling 7-day windows (label W-number of the window start), so the last bar equals the headline. Titles and footers name the window.
- **Gauge equals headline test.** An Apex test seeds, then checks the gauge count (same filter) equals the latest "New accounts approved" KPI and equals the last weekly bar. A static check also reads the gauge report filter.
- **Risk gauges.** Both reports leave out "In progress" rows. KYC pass = approved out of approved plus declined (a referral is not a failure). Seed outcomes change so KYC pass is 93 to 96 percent and manual review share is 8 to 12 percent. The bad week 9 stays: its approvals halve and ID mismatch referrals jump. Approvals stay about 14 a week against target 15. Investment-ready stays 14,000 of 100,000 (14 percent). Gauge bands move to match: KYC green over 90.
- **Device chart.** Stage on the axis (short labels: Start, ID, Address, Review, Done), two series, Mobile and Desktop, stacked bar. Real rows with no device show as "Not recorded".
- **Consent donut.** New formula label "Consent given" / "No consent", percentage shown on the slices.
- **Seed script and test.** `CoinitCeoSeed` outcomes change, the test gains the 93-96 and 8-12 checks. No test is weakened. Seed script rerun after the supervisor deploys the changed Apex.
- Not changed: `sites/`, `networks/`, guest access, `validate.sh`. This job does not deploy.

## Capabilities
### Modified Capabilities
- `ceo-report`: readable headline, one 7-day window, realistic risk gauges, readable device and consent charts.

## Impact
Apex seed class and test, four Lead formula fields (one new, two changed, one consent label, one device label), `Weekly_KPI__c.Week_Label__c`, about eight reports, the dashboard, permission set for new fields (no guest access), docs.

## How you will check it
1. Open CoinIT Back Office, tab CEO Monday, after the supervisor deploys, seeds and refreshes. The top ten tiles show full short titles, no "...". The change row reads like "-17% vs last wk".
2. The 7-day approved gauge, the headline "Approved" tile and the last weekly bar show the same number.
3. The KYC gauge needle sits in the green band at about 94 percent. Manual review sits about 10 percent. The weekly referral chart still shows week 9 as a dip.
4. The mobile versus desktop chart shows readable stage names with Mobile and Desktop bars. The consent donut names "Consent given" and "No consent" with percentages.
5. Look at the 1500 and 390 px screenshots in `docs/` (taken by the supervisor after deploy, because a worker cannot sign in to the org).
