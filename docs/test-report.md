# Permutation test report

Run 2026-12-11 against https://test9.my.site.com/coinit/open-account. Made-up data only; every ID number is masked. Every record the run made (email prefix zzdemo.) was deleted at the end. Run id mxjexxmbwaj.

Result: 16 of 16 permutations passed.

| # | Permutation | Expected | Actual | Result | Bug found |
|---|---|---|---|---|---|
| 1 | Everyday account, matching demo ID, matching proof | Submitted: one Lead (Submitted), one Application Form, CI- reference, address check Match, ID masked; officer approval opens a Checking account with zero balance | CI-2026-755806, Lead Submitted, 1 form, ID *********9085; both checks match; officer view shows masked ID only | PASS |  |
| 2 | Savings account | Submitted with account type Savings, one Application Form; officer referral puts it on hold with no account | CI-2026-746241, Lead Submitted, 1 form, ID *********9085, account Savings | PASS |  |
| 3 | 13-digit ID that fails the strict check | Accepted at the form (length check only); back office ID check does not match and approval is blocked | CI-2026-878164, Lead Submitted, 1 form, ID *********9999; back office says no match; approval blocked | PASS |  |
| 4 | Proof file named mismatch.jpg | Submitted; back office address check says Mismatch | CI-2026-595577, Lead Submitted, 1 form, ID *********9085; address check Mismatch | PASS |  |
| 5 | WhatsApp yes, with consent | Lead keeps WhatsApp yes, consent given, consent time stamped | CI-2026-236272, Lead Submitted, 1 form, ID *********9085; WhatsApp yes, consent given and time stamped | PASS |  |
| 6 | WhatsApp no | Lead keeps WhatsApp no, no consent, no consent time | CI-2026-697766, Lead Submitted, 1 form, ID *********9085; WhatsApp no, no consent | PASS |  |
| 7 | Foreign tax: US person yes | Submitted; tax review required; United States among the tax residencies | CI-2026-929659, Lead Submitted, 1 form, ID *********9085; US person, tax review required | PASS |  |
| 8 | Foreign tax: other country yes | Submitted; tax review required; the other country among the tax residencies | CI-2026-666635, Lead Submitted, 1 form, ID *********9085; Canada recorded, tax review required | PASS |  |
| 9 | No South African tax number, with a reason | Submitted; the reason is kept instead of a number | CI-2026-154540, Lead Submitted, 1 form, ID *********9085; reason kept: South Africa &#124; No tax number, reason A | PASS |  |
| 10 | Not a resident: waiting list | A waiting-list Lead, no Application Form, no application reference | Waiting-list Lead (status New), 0 forms, no reference | PASS |  |
| 11 | ID number of the wrong length | Refused on screen 1 with a clear message; nothing saved | Refused: "It should be 13 digits"; 0 Leads | PASS |  |
| 12 | Very long and accented names | Submitted; first name kept whole up to 40 characters and last name up to 80, accents intact | CI-2026-963370, Lead Submitted, 1 form, ID *********9085; names kept whole at 40 and 80 characters, accents intact | PASS |  |
| 13 | Missing ID photo | Refused on screen 1 with a clear message; nothing saved | Refused: "Please add a photo of your ID document."; 0 Leads | PASS |  |
| 14 | Oversized, non-image and unreadable files as ID photo | Each refused with a clear message; nothing saved | Refused with a message: oversized (16 MB) .jpg, PDF, text renamed .jpg; 0 Leads | PASS |  |
| 15 | Leave at screen 2, resume, finish | The link opens screen 2 with the same reference; finishing gives one Lead and one Application Form | CI-2026-169578, Lead Submitted, 1 form, ID *********9085; resumed on screen 2 with the same reference, then finished | PASS |  |
| 16 | Same email submitted twice | The second is refused clearly, or kept as a separate application with its own reference. Never merged, never two forms on one Lead | Second accepted as a separate application (2 Leads, CI-2026-190655 differs from CI-2026-559751, one form each) | PASS | No duplicate warning: one email can hold two submitted applications and two Application Forms. Back office must spot it by hand. |

## Officer flow and cleanup

| # | Permutation | Expected | Actual | Result | Bug found |
|---|---|---|---|---|---|
| 17 | Officer approves #1 (Everyday) | Approved: person account, Checking account with zero balance, banker task, decision stamped | Approved: person account, Checking account, zero balance, banker task, decision stamped | PASS |  |
| 18 | Officer refers #2 (Savings) | Referred: on hold, Under review, no account | Referred: on hold, Under review, no account, decision stamped | PASS |  |
| 19 | Clean up every record of the run | No zzdemo. Lead, form, profile or person account left | deleted 14 Leads, 13 Application Forms, 1 person accounts, 1 financial accounts, 3 tasks; left {"personAccounts":0,"profiles":0,"forms":0,"leads":0} | PASS |  |

## Bugs and findings

- #16 Same email submitted twice: No duplicate warning: one email can hold two submitted applications and two Application Forms. Back office must spot it by hand.

<!-- notes: kept when the report is rewritten -->

## Notes from the first run (2026-12-11, dev 8e95338 deployed)

- Nothing was changed on the site: no clear and small bug was found, so this change adds only the test script and this report.
- **Open, not fixed: duplicate email (#16).** The same email can submit a second application. It becomes a second Lead and a second Application Form with a different reference. Whether to block it, merge it or warn back office is a product decision, so it is listed as a leftover and not changed here.
- **Observation, low impact [LOW]:** the tax residency text saved on the Lead shows a pipe as `&#124;` in the run output (for example "South Africa &#124; No tax number, reason A"). It was seen only in what the script read back; where it comes from was not traced.
- The run covers the guest page and the Apex the officer screens call. It does not click the officer screens, test a phone camera or the phone's location prompt, or send the resume email.
