# Permutation test report

Run 2026-12-13 against https://test9.my.site.com/coinit/open-account. Made-up data only; every ID number is masked. Every record the run made (email prefix zzdemo.) was deleted at the end. Run id mxl4zmwpsoz.

Result: 18 of 18 permutations passed.

| # | Permutation | Expected | Actual | Result | Bug found |
|---|---|---|---|---|---|
| 1 | Everyday account, matching demo ID, matching proof | Submitted: one Lead (Submitted), one Application Form, CI- reference, address check Match, ID masked; officer approval opens a Checking account with zero balance | CI-2026-689807, Lead Submitted, 1 form, ID *********9085; both checks match; officer view shows masked ID only | PASS |  |
| 2 | Savings account | Submitted with account type Savings, one Application Form; officer referral puts it on hold with no account | CI-2026-901161, Lead Submitted, 1 form, ID *********9085, account Savings | PASS |  |
| 3 | 13-digit ID that fails the strict check | Accepted at the form (length check only); back office ID check does not match and approval is blocked | CI-2026-657770, Lead Submitted, 1 form, ID *********9999; back office says no match; approval blocked | PASS |  |
| 4 | Proof file named mismatch.jpg | Submitted; back office address check says Mismatch | CI-2026-791978, Lead Submitted, 1 form, ID *********9085; address check Mismatch | PASS |  |
| 5 | WhatsApp yes, with consent | Lead keeps WhatsApp yes, consent given, consent time stamped | CI-2026-229603, Lead Submitted, 1 form, ID *********9085; WhatsApp yes, consent given and time stamped | PASS |  |
| 6 | WhatsApp no | Lead keeps WhatsApp no, no consent, no consent time | CI-2026-954038, Lead Submitted, 1 form, ID *********9085; WhatsApp no, no consent | PASS |  |
| 7 | Foreign tax: US person yes | Submitted; tax review required; United States among the tax residencies | CI-2026-637085, Lead Submitted, 1 form, ID *********9085; US person, tax review required | PASS |  |
| 8 | Foreign tax: other country yes | Submitted; tax review required; the other country among the tax residencies | CI-2026-599814, Lead Submitted, 1 form, ID *********9085; Canada recorded, tax review required | PASS |  |
| 9 | No South African tax number, with a reason | Submitted; the reason is kept instead of a number | CI-2026-537670, Lead Submitted, 1 form, ID *********9085; reason kept: South Africa &#124; No tax number, reason A | PASS |  |
| 10 | Not a resident: waiting list | A waiting-list Lead, no Application Form, no application reference | Waiting-list Lead (status New), 0 forms, no reference | PASS |  |
| 11 | ID number of the wrong length | Refused on screen 1 with a clear message; nothing saved | Refused: "It should be 13 digits"; 0 Leads | PASS |  |
| 12 | Very long and accented names | Submitted; first name kept whole up to 40 characters and last name up to 80, accents intact | CI-2026-518798, Lead Submitted, 1 form, ID *********9085; names kept whole at 40 and 80 characters, accents intact | PASS |  |
| 13 | Missing ID photo | Refused on screen 1 with a clear message; nothing saved | Refused: "Please add a photo of your ID document."; 0 Leads | PASS |  |
| 14 | Oversized, text and unreadable files as ID photo; a PDF | The oversized file, a .txt file and a text file renamed .jpg are each refused with a clear message; a PDF is accepted (file name shown); nothing saved | Refused with a message: oversized (16 MB) .jpg, oversized (2 MB) .pdf, text file (.txt), text renamed .jpg; PDF accepted (file icon and name shown); 0 Leads | PASS |  |
| 15 | Leave at screen 2, resume, finish | The link opens screen 2 with the same reference; finishing gives one Lead and one Application Form | CI-2026-712109, Lead Submitted, 1 form, ID *********9085; resumed on screen 2 with the same reference, then finished | PASS |  |
| 16 | Same email submitted twice | The second (same email, other letter case) is accepted as a separate application with its own reference and one form, and flagged Possible_Duplicate__c with Duplicate_Of__c = the first reference. The first is not flagged. Never merged, never blocked | Second accepted as a separate application (2 Leads, CI-2026-490448 differs from CI-2026-375931, one form each); second flagged Possible duplicate of CI-2026-375931, first not flagged | PASS |  |
| 17 | Proof of address as a PDF | Submitted; the PDF is saved, the officer panel can open it, address check Match | CI-2026-968769, Lead Submitted, 1 form, ID *********9085; PDF proof saved, officer can open it, address check Match | PASS |  |
| 18 | Proof of address as mismatch.pdf | Submitted; back office address check says Mismatch | CI-2026-351302, Lead Submitted, 1 form, ID *********9085; PDF proof, address check Mismatch | PASS |  |

## Officer flow and cleanup

| # | Permutation | Expected | Actual | Result | Bug found |
|---|---|---|---|---|---|
| 19 | Officer approves #1 (Everyday) | Approved: person account, Checking account with zero balance, banker task, decision stamped | Approved: person account, Checking account, zero balance, banker task, decision stamped | PASS |  |
| 20 | Officer refers #2 (Savings) | Referred: on hold, Under review, no account | Referred: on hold, Under review, no account, decision stamped | PASS |  |
| 21 | Clean up every record of the run | No zzdemo. Lead, form, profile or person account left | deleted 16 Leads, 15 Application Forms, 1 person accounts, 1 financial accounts, 3 tasks; left {"personAccounts":0,"profiles":0,"forms":0,"leads":0} | PASS |  |

## Bugs and findings

None found in this run.

<!-- notes: kept when the report is rewritten -->

## Notes from the first run (2026-12-11, dev 8e95338 deployed)

- Nothing was changed on the site: no clear and small bug was found, so this change adds only the test script and this report.
- **Open, not fixed: duplicate email (#16).** The same email can submit a second application. It becomes a second Lead and a second Application Form with a different reference. Whether to block it, merge it or warn back office is a product decision, so it is listed as a leftover and not changed here.
- **Observation, low impact [LOW]:** the tax residency text saved on the Lead shows a pipe as `&#124;` in the run output (for example "South Africa &#124; No tax number, reason A"). It was seen only in what the script read back; where it comes from was not traced.
- The run covers the guest page and the Apex the officer screens call. It does not click the officer screens, test a phone camera or the phone's location prompt, or send the resume email.

## CEO Monday dashboard (PRD 7, simulated demo data)

Status: built and checked by `scripts/validate.sh` (check-only deploy, all Apex tests, and the static dashboard check). **To be screenshotted by the supervisor after deploy and seed**, desktop and phone width, saved in `docs/`. Until then each tile is described by what it must show; any blank or error tile goes back to this job.

| # | Tile (band) | Type and source report | What the CEO sees | Screenshot check |
|---|---|---|---|---|
| 1 | Headline: five numbers vs last week | Table, Headline Strip (weekly KPIs) | Five rows: accounts approved, applications started, approval rate, days to approve, cost per approved, each with arrow, percent change and good or watch, and the value | to be screenshotted |
| 2 | Growth: approved, 7 days (target 15) | Gauge, approved last 7 days | One number near the target of 15, red under 11, amber to 15, green above | to be screenshotted |
| 3 | Growth: approved, 30 days (target 65) | Metric, approved last 30 days | Count of approvals in 30 days with colour against 65 | to be screenshotted |
| 4 | Growth: accounts approved per week | Column, approvals by week | 13 weekly bars with a mid-period bump and a dip (first and last are part weeks) | to be screenshotted |
| 5 | Growth: approvals by channel and week | Stacked column, matrix by week and channel | Six channel colours per week; App largest, Influencer smallest | to be screenshotted |
| 6 | Funnel: where applications got to | Bar, funnel | Five stages 1 Started to 5 Approved with counts | to be screenshotted |
| 7 | Funnel: where people give up | Bar, give-up stage | Unfinished applications by stage stopped at | to be screenshotted |
| 8 | Funnel: mobile versus desktop | Grouped column, matrix stage by device | Stage counts split Mobile and Desktop (real applications under blank) | to be screenshotted |
| 9 | Speed: average and 90th pct days | Line, speed trend (weekly KPIs) | Two falling lines, 90th percentile above the average; bump in week 9 | to be screenshotted |
| 10 | Speed: open more than 3 days | Metric, open over 3 days | Count of open applications older than 3 days | to be screenshotted |
| 11 | Speed: ten oldest open applications | Table, open over 3 days | Ten application references (CI-SIM-nnn and real CI-yyyy-nnnnnn) with days open, oldest first | to be screenshotted |
| 12 | Cost: marketing spend by channel (ZAR) | Bar, campaign spend | Six bars; Influencer biggest | to be screenshotted |
| 13 | Cost: cost per approved account (ZAR) | Bar, cost per approved | Six bars; App shortest, Influencer longest | to be screenshotted |
| 14 | Risk: referrals by reason and week | Stacked column, matrix | ID mismatch, address mismatch, duplicate email, other per week; spike in week 9 | to be screenshotted |
| 15 | Risk: share needing manual review | Gauge, manual review share | Percent of submitted applications under review | to be screenshotted |
| 16 | Risk: KYC pass rate | Gauge, KYC pass rate | Percent approved of decided or referred | to be screenshotted |
| 17 | Risk: WhatsApp consent coverage | Donut, consent | Yes and No slices of approved customers | to be screenshotted |
| 18 | Customers: investment-ready (of 100k) | Metric, investment-ready | 14,000 (14.0 percent of 100,000 in the footer) | to be screenshotted |
| 19 | Customers: first-month activation | Bar, customer activation | Six channels, App highest | to be screenshotted |
| 20 | Customers: early balance (ZAR) | Column, customer activation | Six channels, App highest, Influencer lowest | to be screenshotted |

What was checked in this job: seed rules in `CoinitCeoSeed_Test` (12 weeks, six channels, star and weak channel, bad week, every report has rows, rerun and remove touch only seed rows, 14.0 percent kept); every dashboard source is a Summary or Matrix report with a grouping (`scripts/check-dashboards.py`, with a self-test that proves a tabular source fails). The 90th percentile is not a report aggregate, so the seed works it out per week and stores it in the weekly KPI rows; real applications do not move that line.
