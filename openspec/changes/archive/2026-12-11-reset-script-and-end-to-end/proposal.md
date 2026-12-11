## Why
PRD 5 tasks 5 and 6 (R6). The demo needs a safe way back to a clean state after test applications, proof that Thandi Mokoena still works after a reset, and an end-to-end check on the live site.

## What Changes
- New `scripts/apex/reset-demo.apex`. It removes only demo test applications whose email starts `zzdemo.`: the Lead, Application Form and product line, party profile and sample check records, the person Account the approval made, its financial accounts, balances, parties, tasks and photos. It never touches a record whose email starts `zzseed.` (another job's report data). It restores Thandi Mokoena (form Submitted, line Submitted, profile back in review, financial accounts and tasks made by a decision removed). It prints counts only, never names or ID numbers.
- Agent flow `CoinIT_Application_Status`: today it needs the profile to have an Account, so a site applicant (profile has a Lead, no Account yet) is told "could not verify". Fix: verify on email and date of birth only, then find the form by Account or by Lead. Date of birth comes from the ID number, as the R1 flow already does. The approved message stops saying "savings". Apex test runs the flow.
- Smoke test gains `approve` and `refer` runs: submit with sample photos, read the officer review view (both photos open, ID shown masked), decide, check the account, Lead, form and agent answer, then clean up with the reset logic.
- `docs/demo-script.md` gets the officer app and KYC queue URLs.
- Real bugs found on the way get a fix and a test.

## Limits
- The officer screens are checked through the same Apex the page calls, as the signed-in admin. I do not sign in to the Salesforce web UI, so I cannot click the officer app. Reported as not checked.
- The script is anonymous Apex, so it has no Apex test class. A Node test checks its safety rules, and the live run checks the result.

## Capabilities
### New Capabilities
- `demo-reset`: remove demo test applications and restore the demo customer.

## Impact
`scripts/apex/reset-demo.apex`, `scripts/smoke/*`, `CoinIT_Application_Status`, a new Apex test, `docs/demo-script.md`. No guest access change. No change to sites or networks.

## How you will check it
1. Run `node scripts/smoke/smoke.mjs`. You see PASS for happy, mismatch, resume, approve and refer, then a cleanup line with nothing left.
2. Run `sf apex run -f scripts/apex/reset-demo.apex -o fsc-demo`. You see counts of what it removed and "Thandi Mokoena restored". Records starting `zzseed.` are still there.
3. In CoinIT Onboarding, open the KYC queue: Thandi Mokoena's form shows as Submitted again and can be approved or referred.
4. Ask the agent "Where is my application?" with a site applicant's email and date of birth. It gives the right status.
5. Open `docs/demo-script.md`: the officer app and KYC queue links are there.
