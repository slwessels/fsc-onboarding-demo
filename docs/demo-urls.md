# CoinIT demo URLs

Everything here is made up. Salesforce paths are relative: add your org's own address in front (it is not kept in this repo). The public site address is the one in the README.

## Public site (no login)
| Page | URL |
| --- | --- |
| Home | https://test9.my.site.com/coinit/ |
| Open account | https://test9.my.site.com/coinit/open-account |
| Open account, from the Email campaign | https://test9.my.site.com/coinit/open-account?channel=Email |
| Open account, other channels | `?channel=SMS`, `?channel=App`, `?channel=Web`, `?channel=Influencer`, `?channel=Agent%20network` |
| Invest (login needed) | https://test9.my.site.com/coinit/invest |

Any other or missing `channel` value is stored as Web.

## Salesforce (sign in, app CoinIT Back Office)
| What | Path |
| --- | --- |
| CoinIT Back Office app | pick it in the App Launcher |
| Leads, list view "CoinIT applications" | `/lightning/o/Lead/list` |
| Application Forms | `/lightning/o/ApplicationForm/list` |
| CEO Monday tab (opens the dashboard) | `/lightning/n/CEO_Monday` |
| Ready to invest tab (app CoinIT Onboarding, made-up customers; seed with `scripts/11-seed-ready-to-invest.apex`) | `/lightning/n/Ready_To_Invest` |
| Reports, folder CoinIT Reports | `/lightning/o/Report/home` then folder **CoinIT Reports** |
| Dashboard CoinIT_CEO_Monday (title "CEO Monday (simulated demo data)") | `/lightning/o/Dashboard/home` then folder **CoinIT Reports**, or the CEO Monday tab |
| Dashboard CoinIT_Customer_360 (title "Customer 360 (synthetic)"; seed tile 1 with `scripts/14-seed-customer-360.apex`) | `/lightning/o/Dashboard/home` then folder **CoinIT Reports** |
| Simulated marketing campaign data | `/lightning/o/Campaign_Result__c/list` |
| Simulated customer base | `/lightning/o/Seed_Customer_Base__c/list` |

## Reports in the folder CoinIT Reports
All are named "Simulated demo data: ..." (some "Sim demo"). The application reports include both seed rows and real test applications. To see only real ones, edit the report and add the filter Is Seed equals False.

| Report | Source |
| --- | --- |
| approved last 7 days, approved last 30 days, approvals by week, approvals by channel and week | application data |
| funnel, give-up stage, funnel by device | application data |
| open over 3 days (ten oldest, with references) | application data |
| referrals by reason and week, manual review share, KYC pass rate, consent | application data |
| apps by channel, days to approve | application data (not on the dashboard) |
| campaign spend, cost per approved | simulated campaign data |
| headline strip, speed trend | simulated weekly KPIs |
| investment-ready, activation and early balance | simulated customer base |

All reports are Summary or Matrix; `scripts/validate.sh` fails if a dashboard tile reads anything else.

## Making the seed data
    sf apex run -f scripts/9-seed-ceo-report.apex -o <org>

Remove it again (seed rows only): `sf apex run -f scripts/10-remove-ceo-seed.apex -o <org>`.
