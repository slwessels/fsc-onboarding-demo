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
| Reports, folder CoinIT Reports | `/lightning/o/Report/home` then folder **CoinIT Reports** |
| Dashboard CoinIT_CEO_Monday (title "CEO Monday (simulated demo data)") | `/lightning/o/Dashboard/home` then folder **CoinIT Reports**, or the CEO Monday tab |
| Simulated marketing campaign data | `/lightning/o/Campaign_Result__c/list` |
| Simulated customer base | `/lightning/o/Seed_Customer_Base__c/list` |

## Reports in the folder CoinIT Reports
All are named "Simulated demo data: ...". The application reports have the filter Is Seed on: edit the report and remove it to see only real test applications.

| Report | Source |
| --- | --- |
| apps by channel | application data |
| funnel | application data |
| days to approve | application data |
| approved this week | application data |
| open over 3 days | application data |
| consent | application data |
| campaign spend | simulated campaign data |
| investment-ready | simulated customer base |

## Making the seed data
    sf apex run -f scripts/9-seed-ceo-report.apex -o <org>
