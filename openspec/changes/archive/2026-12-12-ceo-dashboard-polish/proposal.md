## Why
The deployed CEO Monday dashboard has three faults. The headline strip and the oldest-open table show a red error ("table has no numeric column"). The two risk gauges show 264% to 5,5k%. Week labels on the axes are cut off. A scripted refresh is missing, so the dashboard shows "No data" until someone clicks Refresh.

## What Changes
- **Gauge scale (root cause found).** `Lead.Manual_Review__c` and `Lead.KYC_Pass__c` are Percent formulas that return 100 or 0. A Percent formula counts 1 as 100%, so each row is 10000% and the average reads 5,535%. The formulas return 1 or 0. The gauges run 0 to 100 with real values. Manual review: green under 10, amber 10 to 20, red over 20. KYC pass: red under 60, amber 60 to 75, green over 75. Source of the cause: the live gauge value 5534.59 read from the dashboard API (read only).
- **Headline strip.** The Table is replaced by five Metric tiles in a row (Metric tiles already render in this org). Each tile shows the latest week value. Under it, five change tiles show the signed change against last week (for example +12%) with green or red by whether the move helps the bank. New formula `Weekly_KPI__c.Change_Pct__c`, five small Summary reports, report type and permission set get the field. The arrow is the sign plus colour plus a label "up or down vs last week", not a glyph, because a Metric number cannot carry one.
- **Oldest open applications.** The report already has a numeric column (days open), and the Table still fails, so a Table is not reliable here. It becomes a Bar chart: application reference against days open, ten oldest first. Bar charts already render in this org.
- **Week labels.** The API has no calendar-week grouping, so three formula fields (`Lead.Decision_Week__c`, `Lead.Started_Week__c`, `Weekly_KPI__c.Week_Label__c`) give labels like W38 and the five weekly reports group by them. They sort in order inside one year.
- **Dashboard limit.** A dashboard holds 26 components at most, so the 30-day approved metric, the early balance chart and the open-over-3-days metric are removed. The oldest-open bar chart is widened.
- **Lower dashboard rows.** The live API shows data for the customer base, investment-ready, activation and consent tiles. I re-check each after deploy.
- **Refresh script.** `scripts/refresh-ceo-dashboard.sh` looks the dashboard up by DeveloperName and sends the PUT refresh. `docs/demo-script.md` mentions it.
- Not changed: `sites/`, `networks/`, tests (none weakened), `validate.sh`, guest access. No deploy by this job.

## Capabilities
### Modified Capabilities
- `ceo-report`: headline tiles, gauge scales, shorter week labels, scripted refresh.

## Impact
Two Lead formulas, one Weekly_KPI field, report type, permission set, about eight reports, the dashboard, one script, docs. A seed test asserts the gauge values are 0 to 100 and the change field matches.

## How you will check it
1. After deploy, run `scripts/refresh-ceo-dashboard.sh`, then open CoinIT Back Office, tab CEO Monday. The top shows five number tiles with a row of change tiles under them. No red error.
2. Row 3, right: a bar chart of ten application references with days open. No red error.
3. Risk row: both dials read between 0 and 100 percent, the needle sits at the value and the bands are green, amber, red.
4. Week axes show short labels. Scroll to the bottom: customers, investment-ready, activation and consent all show data.
5. Look at the 1500x2600 screenshots in `docs/`.
