## Why
Owner decisions 2026-12-12. (3) The old draft object and its code are unused since the application is saved at the end of screen 1. Keeping them leaves dead code and an extra permission set. (4) The "continue your application" email was built behind a switch and is still off.

## What changes
- Remove `Application_Draft__c`, `CoinitDraftController` and its test, the `CoinIT_Bank_Drafts` permission set, `scripts/5-assign-drafts.apex`, and wording that mentions drafts in README and seed notes.
- Checked first: no LWC, flow, page or other Apex calls the draft code (search of the repo). The org holds one draft record, made-up demo data (`thandi.demo@example.com`, created 2026-12-10). The destructive deploy removes it with the object.
- Destructive change files in `destructive/`. The supervisor deploys them after the normal deploy.
- Resume email: stays behind `Coinit_Switch__c.Email_Resume_Link__c`. Add a limit of one email per Lead per hour (new Lead field, set by Apex only). Body holds the reference and the link only. Subject: "Continue your CoinIT application CI-...". No ID number or other personal data.
- Repo holds a placeholder sender (`no-reply@coinit.example.com`). The org gets its own value: deliverability set to All email, one organisation-wide sender, switch ticked. If the sender needs a verification click by a human, work stops and the owner is told what to click.
- Test: the email is built and its result checked with `Test.startTest` and `Limits.getEmailInvocations`; made-up address only. A smoke step proves one email is queued for a made-up address.
- No change to guest access.

## How you will check it
1. Open the site, fill About you with made-up details (email `zzdemo.x@example.com`) and press Next. You see the CI- reference and the resume link on screen.
2. In Salesforce Setup, search Deliverability. You see Access level "All email".
3. In Setup, Organization-Wide Addresses, you see one CoinIT sender marked Verified.
4. In Setup, search Draft. Application Draft is gone; permission set "CoinIT Bank Drafts" is gone.
5. Email delivery itself (the message in a real inbox) is not shown here: tests only prove it is queued.
