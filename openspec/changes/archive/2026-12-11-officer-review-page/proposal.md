## Why
PRD 5 R2 and R5. Site applications reach the officer as an Application Form with a Lead and no account. The officer page shows only the review flow, and the queue hides forms without an account.

## What Changes
- Add the `coinitIdCheck` panel to `CoinIT_KYC_Application`: applicant details, ID photo, proof of address photo (both open in full), Home Affairs comparison, next to the Approve / Refer flow with screening and risk.
- New Apex action `CoinitIdentityGate`, called by `CoinIT_KYC_Review`. It sets the identity result from the panel verdict (match gives Accepted, anything else gives Rejected) and says whether approval is allowed. A mismatch blocks approval in the flow, checked again when the officer presses Next.
- The review flow finds the party profile by Lead when the form has no account yet, and shows the applicant name from the profile.
- Queue `CoinIT_KYC_Queue` no longer requires an account.
- Proof of address stored as a file is also found by the panel.
- Thandi Mokoena (account, no Lead) is unchanged: no panel verdict, so her identity result and approval behave as before.
- Approve and Refer logic is not changed (J3 owns it). No guest access changes.

## Capabilities
### New Capabilities
- `officer-review`: one review screen and queue for site applications.

## Impact
`CoinIT_KYC_Application`, `CoinIT_KYC_Queue`, `CoinIT_KYC_Review`, `CoinitIdCheckController`, new `CoinitIdentityGate` and tests.

## How you will check it
1. Submit an application on Open account with a made-up name matching the demo ID (ends 9999) and two photos. Open the CoinIT Onboarding app, KYC queue: the new form is listed.
2. Open it. You see the ID check panel with both photos (select each to open in full), screening and risk, and the Approve / Refer flow on one page.
3. Submit another with a name that differs from the Home Affairs record. The panel says "Check needed". Choose Approve and press Next: you see "Approval not allowed". Nothing is created.
4. Open Thandi Mokoena's form in the queue: it is still listed and can be approved or referred.
