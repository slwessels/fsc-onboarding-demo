# CoinIT bank demo site

CoinIT is a **fictional** South African bank, built to show a modern digital onboarding journey on Salesforce: a public website (Experience Cloud, LWR), a multi-step application with simulated tax, Home Affairs and document checks, and a back-office view. Everything is made up. It is not a real bank, is not affiliated with any real bank, and offers no financial services. Do not enter real personal details.

| Page | URL | Component | Access | Saves |
| --- | --- | --- | --- | --- |
| Home | `/` | `coinitHome` | Public | nothing |
| Open account | `/open-account` | `coinitOpenAccount` | Public | Lead and its document photos |
| Invest | `/invest` | `coinitInvest` | Requires login | Case |

## Saving and resuming an application
- Next on About you creates one Lead (status In progress) and shows its CI- reference. Where you live (screen 2), South African tax, Foreign tax and submit update the same Lead.
- "Use my current location" on screen 2 is simulated: after our own wording and the browser's prompt, the position is never read, kept or sent, and `CoinitAddressMock` returns a made-up address the customer can edit. Submit needs a saved address. Foreign tax answers are saved on "Next: review".
- Screen 5, Review and declare, shows every answer with the ID and tax numbers masked, and the declaration and Submit. Edit opens one screen and "Save and back to review" returns. Thumbnails show only photos added in this visit; after reopening, the review says they are saved without a preview.
- The page shows a link `.../open-account#resume=<reference>.<code>` and the browser remembers the same two values. Only a hash of the code is stored on the Lead. A signed-in customer also gets their own latest unfinished application. The ID number is shown again only masked.
- Back office: Leads, list view "CoinIT applications" (field access is in the `CoinIT_Bank_Demo` permission set).
- Submit also sets the Lead Status to `Submitted` and creates one Application Form linked to the Lead. If the form cannot be saved, nothing is submitted. Applications submitted earlier have none.
- Back office app CoinIT Back Office: the Application Forms tab and the Lead page show the ID check panel (laid out as slide 7 of the panel deck): the ID and proof photos with file links on the left; on the right the given details against the simulated Home Affairs record with a tick where they match, and an address check with one row per field (Street, Suburb, City, Province, Postal code; typed next to the simulated read of the proof, a tick or cross per row) under the overall Match or Mismatch. The simulated register finds every ID number that is not blank: it does not test the check digit, and what it cannot read (gender, citizenship) says "Not stated". For an impossible or missing date it uses the nearest real one (none at all: 1 January 1990) and says "(simulated correction)" on both sides. An application with such an ID number can therefore be approved and counts as identity checked, which is acceptable only because the register is simulated. The demo sequences 9998 (different surname) and 9997 (deceased) still flag and block approval. Only a blank ID number has no record: the table then shows what the customer gave, with "No record" in the Home Affairs column and no ticks. The Application Form header shows the form number, Lead, Stage and Submission Date (compact layout `CoinIT_KYC_Header`). Application Forms open on the page `CoinIT_KYC_Application` in every app (desktop default, and set in both CoinIT apps). Under the panel it has the ID capture and Personal details cards (`coinitApplicantDetails`: ID document file, masked ID, date of birth, gender and citizenship read from the ID number, contact details, home address, account type, tax residency with any tax number masked), then the decision flow, the standard record details and the related lists.
- KYC officer decision: flow `CoinIT_KYC_Review` calls `CoinitDecision`. Approve makes a Person Account (never lead conversion), opens an Everyday (Checking) or Savings financial account (zero balance if no deposit), sets Approved, stamps the Lead (`Decision_Date__c`, `Decision_By__c`, `Decision_Reason__c`) and creates the banker task. A person account with the same email stops the approval. Refer sets On Hold, Under review and Need More Info. Any failure rolls everything back.
- Agent flow `CoinIT_Application_Status` answers "Where is my application?" for a site applicant (no account yet) from email and date of birth. The site does not collect date of birth: the R1 flow derives it from the 13-digit ID number into the party profile (empty if it does not parse).
- Unfinished applications are deleted 30 days after the last save, once the daily job is scheduled: `sf apex run -f scripts/7-schedule-cleanup.apex -o <org>`.
- Emailing the link is behind the custom setting CoinIT Switch, and is off until set. To turn it on, set the organisation default: tick Email Resume Link, set Site URL (the site's https address, without the page) and Sender Address (a verified organisation-wide address; the org needs Deliverability set to All email). The repo holds no real sender; use `no-reply@coinit.example.com` only as a placeholder. At most one email per Lead per hour (`Resume_Email_At__c`). The email holds the reference and the link only: no ID number, name or other personal data. The smoke happy run checks that one is queued for its made-up address when the switch is on.
- Hardening: Submit checks on the server that both photos exist. Next/Back and the fields are locked while a screen saves or a photo is shrunk or sent. The location lookup gives up after 10 seconds, asks before replacing a typed address, and "No, clear it" undoes only what it filled. A proof added before the address has no address read until the address is saved (no false Mismatch). The page sends a random start key, so a repeated start returns the same application (only a hash is stored in `Start_Key_Hash__c`). Five wrong resume codes for one application pause resume for 15 minutes (`Resume_Fail_Count__c`, `Resume_Fail_At__c`; no IP is used, so someone who knows a reference can pause its owner for 15 minutes). A bad resume link opens the application stored in the browser, with a message. `resume` returns `problem` text instead of an error so wrong tries are counted.

## Documents
- About you asks for a photo of the ID document before Next. `coinitDocument` shrinks it in the browser; the upload needs the application's reference and resume code. JPG, PNG or PDF (PDF up to 1.5 MB; the page cannot shrink or preview a PDF, so it shows a file icon and the name). Other types are refused. A re-take replaces the earlier file.
- Photos are classic Attachments on the Lead, not Files: a guest cannot see a File again after creating it, so it could never replace one. Back office sees them in the ID check panel. The 30-day cleanup removes them with the Lead.
- Where you live also asks for a proof of address (bill, bank statement or lease, dated within 3 months). Its address "read" is simulated (`CoinitAddressMock.read`): it echoes the typed address; a file name containing `mismatch` (also `mismatch.pdf`) gives a different made-up one. The officer panel opens a PDF in a new tab.
- Possible duplicate: when an application is saved (About you) and again at submit, Apex looks for another Lead with the same email, ignoring letter case, and sets `Possible_Duplicate__c` and `Duplicate_Of__c` (the other CI- reference). The customer sees nothing and nothing is blocked or merged. The flow copies both onto the Application Form; the officer sees "Possible duplicate of CI-..." at the top of the ID check panel, and the KYC queue and Lead list have the two columns.

## Working on it (dev factory)
Jobs branch from `dev`. Check a change with `scripts/validate.sh` (does not change the org). After merge to `dev` the owner runs `factory deploy coinit`, which deploys from `dev` and publishes the site. `main` is only updated by the owner's release PR. See CLAUDE.md.

## Smoke test and demo
- `node scripts/smoke/smoke.mjs` runs the happy, resume, mismatch, approve, refer and Thandi journeys on the live site with made-up data, then removes its records.
- `node scripts/smoke/layout-audit.mjs` checks the live home, invest login gate and every open-account screen at 390, 768 and 1440 px for overflow, tap targets under 44px, labels, alt text, contrast and focus order. Results: [docs/test-report-mobile.md](docs/test-report-mobile.md).
- `sf apex run -f scripts/apex/reset-demo.apex -o fsc-demo` puts the demo back: removes every `zzdemo.` test application (Lead, form, profile, person account, financial account, tasks), never a `zzseed.` record, and restores Thandi Mokoena. See [scripts/smoke/README.md](scripts/smoke/README.md).
- [docs/demo-script.md](docs/demo-script.md) is a 10 minute walkthrough for presenting the demo.

## CEO Monday report (PRD 6, simulated demo data)
- `/open-account?channel=Email` (also SMS, App, Web, Influencer, Agent network) is stored on the Lead as Source Channel; anything else becomes Web. Leads also get Started On, and Days To Decision is Decision Date minus Started On.
- `CoinitCeoSeed` makes 12 weeks of made-up history (PRD 7): about 317 Leads (email `zzseed.NNN@example.com`, references `CI-SIM-NNN`, Is Seed ticked) with channel, device, referral reason and funnel stage, their Application Forms, `Campaign_Result__c` (spend and approved per channel per week), `Weekly_KPI__c` (headline numbers with last week's value, plus 90th percentile days) and `Seed_Customer_Base__c` (100,000 customers, 14,000 holding an investment product = 14.0 percent, activation and early balance). Story: seasonal bump, App is the star channel, Influencer the weak one, week 9 is a simulated ID check outage. Run it with `sf apex run -f scripts/9-seed-ceo-report.apex -o fsc-demo`; running it again rebuilds only seed rows. `scripts/10-remove-ceo-seed.apex` removes them.
- Reports and the dashboard `CoinIT_CEO_Monday` are in the folder CoinIT Reports; the app CoinIT Back Office has the tab CEO Monday. Every tile reads a Summary or Matrix report (checked by `scripts/check-dashboards.py`, which `scripts/validate.sh` runs). Reports include real test applications next to the seed rows; add the filter Is Seed equals False to see only real ones.
- URLs and the talk track are in [docs/demo-urls.md](docs/demo-urls.md) and [docs/demo-script.md](docs/demo-script.md).

## Ready to invest view (made-up demo data)
- App CoinIT Onboarding, tab "Ready to invest" (`/lightning/n/Ready_To_Invest`): approved customers (Application Form Stage Approved, with a person account) who have no active Investment Account, longest wait first. Shows name, CI reference, approved date, days since approval, last activity (App or Web, from the account fields Last Activity At and Channel; "None held" when blank) and a red "Resolve first" flag with the case number when the customer has an open Case (the site's own investment request Cases do not count).
- `CoinitReadySeed` makes 9 made-up customers (`zzdemo.ready.NN@example.com`): 7 ready, 2 of them with an open issue, 1 already investing, 1 not approved. Expect 7, 2 and 41 days longest wait. Run `sf apex run -f scripts/11-seed-ready-to-invest.apex -o fsc-demo`; run it again to rebuild; `scripts/12-remove-ready-to-invest.apex` removes them. It touches only accounts with that email prefix. It makes no Leads, so CEO Monday does not move.

## Customer 360 (synthetic) dashboard
- Dashboard `CoinIT_Customer_360` (title "Customer 360 (synthetic)") in the folder CoinIT Reports. CEO Monday and CoinIT Pipeline are unchanged. Three tiles, all synthetic:
  1. **Cost-to-income ratio, % by week**, headed "Illustrative (synthetic data only)". A mock-up until phase one connects the finance data. `CoinitCustomer360Seed` makes 12 made-up weekly `Weekly_KPI__c` rows (KPI "Cost-to-income % (illustrative)", 58.4 falling to 55.0). Run `sf apex run -f scripts/14-seed-customer-360.apex -o fsc-demo`; `scripts/15-remove-customer-360.apex` removes them. It touches no other KPI row. The CEO Monday seed (scripts 9 and 10) deletes every `Weekly_KPI__c` row, so run script 14 again after it.
  2. **Products held per customer**, by channel: (customers + investment customers) / customers from the simulated customer base, so one everyday account each plus one for investors (1.14 overall).
  3. **Ready to invest, not yet investing**, by channel: customers minus investment customers in the simulated customer base (86,000 of 100,000). Same rule as the Ready to invest tab: approved, no investment product.
- Tiles 2 and 3 read the CEO Monday seed (`scripts/9-seed-ceo-report.apex`); no new data. Refresh after deploy and seeding: `DASHBOARD=CoinIT_Customer_360 scripts/refresh-ceo-dashboard.sh`.

## Release
    sf project deploy start -o fsc-demo --dry-run
    sf project deploy start -o fsc-demo --test-level RunSpecifiedTests --tests CoinitBankController_Test --tests CoinitApplicationController_Test --tests CoinitAddressMock_Test --tests CoinitResumeEmail_Test --tests CoinitApplicationCleanup_Test --tests CoinitDocumentController_Test --tests CoinitIdCheck_Test --tests CoinitOnFileLookup_Test
    sf community publish --name "CoinIT Bank" -o fsc-demo

## New org
Create the site before deploying its pages:
    sf community create --name "CoinIT Bank" --template-name "Build Your Own (LWR)" --url-path-prefix coinit -o <org>
Check the site folder name matches (`sf org list metadata -m DigitalExperienceBundle -o <org>`).
`networks/` holds an email sender address that may need changing for another org.

## Pull changes made in Experience Builder
    sf project retrieve start -o fsc-demo -m DigitalExperienceBundle:site/CoinIT_Bank1

## Access (run in order in a new org, after the first deploy)
    sf apex run -f scripts/1-admin-role.apex          # admin needs a role to own customer accounts
    sf apex run -f scripts/2-demo-customer.apex       # test customer
    sf apex run -f scripts/3-assign-access.apex       # guest and customer permission sets
    sf apex run -f scripts/4-send-password-email.apex
    sf apex run -f scripts/7-schedule-cleanup.apex    # daily deletion of old unfinished applications

### Investment demo customer: Sipho Nkosi is now Thabo Nkosi
In an org seeded before this change, deploy first, then run these once, in this order. Do not run script 6 before script 16, or it makes a second customer.

    sf apex run -f scripts/16-rename-invest-customer.apex -o fsc-demo   # contact, contact email, account
    sf apex run -f scripts/17-rename-invest-login.apex -o fsc-demo      # site login

Both stop unless they find exactly the expected record, and are safe to run again. The login name changes from `coinit.sipho.` to `coinit.thabo.` at the start (the rest stays); the password is not reset. The other demo customers and the seeded Leads called Sipho keep their names.

Live at https://test9.my.site.com/coinit

## On-file lookup (demo notes)
The invocable action `CoinIT: what is on file` (`CoinitOnFileLookup`) takes an application reference, an email and a consent flag. It answers `OK`, `CONSENT_NEEDED` or `NO_MATCH`, with item names that are on file, out of date or needed. It never returns a value.

Consent wording, version `reuse-v1-2026-12` (the agent must show it and pass `true` only if the customer agrees):

> I agree that CoinIT may use the details and documents I gave when I applied for my account for this investment application.

Limits of the demo:
- The identity check is demo level: reference plus email. There is no rate limit, and the reference is six random digits.
- Consent is trusted from the caller. The Lead keeps the latest consent, not a history.
- An application that is not finished, or was refused (status In progress or Declined), gives `NO_MATCH`.
- A Lead planted with someone else's email has its own reference. A planted application can also be finished, and would then be answered, and when the resume email is on its reference is emailed to the typed address. The real limit is that the lookup only answers from it if the owner of the address quotes the planted reference as their own. No values leak.
- A converted Lead gives `NO_MATCH`, so leave the demo customer's Lead unconverted.
- "On file" means received from the applicant, not verified by the bank.
- Proof of address is out of date after 90 days, counted from the date the applicant gave for the document (else the upload date), South African time. That date is not checked against the photo. The apply page accepts up to 3 months, so a 91 or 92 day old proof can already be out of date.
- Investment answers are always asked again: they are saved on a Case, which has no link to an application reference.
- The permission set `CoinIT_Bank_OnFile` is for the agent user. It is not assigned by the deploy. Never give it to the guest user.

Check it with made-up details:

1. On `/open-account`, answer Yes to the South African resident question. On About you, fill in the fields with the ID number `9004129999085`, add a photo of the ID document (any test picture) and press Next.
2. On Where you live, fill in a made-up address, choose Bill, Bank statement or Lease, give a recent date on the document, add a test picture and press Next.
3. Finish South African tax and Foreign tax, press "Next: review", check the review, tick the declaration and press Submit. Note the application reference. An unfinished application gives `NO_MATCH`.
4. In Developer Console, Execute Anonymous, run the block below with your reference and email. Expect `OK`; on file: name and contact, identity check, tax residency, proof of address; the six investment items needed. A different email gives `NO_MATCH`; `false` consent gives `CONSENT_NEEDED`.

```apex
CoinitOnFileLookup.Request r = new CoinitOnFileLookup.Request();
r.applicationReference = 'CI-2026-000000';   // the reference shown after you applied
r.email = 'demo.applicant@example.com';      // the email on that application
r.consentToReuse = true;                     // false gives CONSENT_NEEDED
CoinitOnFileLookup.Result res = CoinitOnFileLookup.lookup(new List<CoinitOnFileLookup.Request>{ r })[0];
System.debug('Status: ' + res.status);
System.debug('On file: ' + res.onFile);
System.debug('Out of date: ' + res.outOfDate);
System.debug('Needed: ' + res.needed);
```

## Not done yet
- Agentforce chat on the pages.
- No spam protection on the public application form.
