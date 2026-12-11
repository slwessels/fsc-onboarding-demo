# Create the Application Form with a record-triggered flow

## Why
PRD 5 R1 (jobs J1). The site saves a Lead. The KYC officer screen reads an Application Form. Today Apex in `CoinitApplicationController.submit` makes a bare form (UsageType Onboarding, no product, no party). The officer needs the full set, and a failed form must not stop the customer's submission.

## What changes
- Retrieve the officer metadata from the org into the repo, unedited: app `CoinIT_Onboarding`, list view `ApplicationForm.CoinIT_KYC_Queue`, page `CoinIT_KYC_Application`, flows `CoinIT_KYC_Review` and `CoinIT_Application_Status`.
- New record-triggered flow `CoinIT_Create_Application_Form` on Lead. It runs when `Application_Status__c` becomes Submitted and, if the Lead has no form yet, creates: ApplicationForm (Stage Submitted, UsageType DepositOrigination, SubmissionDate today), one ApplicationFormProduct (Everyday = Retail Checking Account, Savings = Retail Savings Account, visible status Submitted), one PartyProfile (LeadId, name, email, phone, date of birth when the ID number parses as YYMMDD), and sample identity, screening and risk records named "(sample)".
- Every step has a fault path. A failure writes a short message to the new Lead field `Application_Form_Error__c` (back office only) and the submission still succeeds.
- Remove the Apex `createApplicationForm` and its rollback from `submit`. The flow is the only creator, and it checks for an existing form.
- Tests (Apex, which run the flow): guest submit, second save, In progress, failure, product per account type, date of birth.
- `scripts/validate.sh` also checks the `flows` folder (it was left out).
- No guest access is widened. The flow runs in system mode. The new field is on the back-office permission set only.

## Differences found in the org (officer items vs the spec)
1. The retrieved `ApplicationForm.object-meta.xml` is an empty shell (needed only to carry the list view).
2. Queue `CoinIT_KYC_Queue` filters `Account != null`, so a new form never shows. Fixed in J2 (R5). It also requires UsageType DepositOrigination, which R1 now sets (Apex set Onboarding).
3. Page `CoinIT_KYC_Application` holds only the review flow, no `coinitIdCheck`, no documents (J2).
4. `CoinIT_KYC_Review` reads the customer and PartyProfile through `ApplicationForm.AccountId`, creates a Savings account only, and logs no Person Account or Lead status change (J3). A site form has no account yet.
5. `CoinIT_KYC_Review` approves only when identity is Accepted, screening Clear and risk not High. The sample records are set to Accepted, Clear and Low so the path works until J2 ties identity to the panel verdict.
6. The old test "submit fails as a whole when the form cannot be saved" contradicts R1 (submit still succeeds). It is replaced by a test of the new rule.
7. `scripts/apex/reset-demo.apex` does not exist (J4).

## Not in scope
R2 to R6, queue filter, page change, reset script.

## How you will check it
1. On the live site open Open account, finish it with made-up data (ID 9004129999085) and submit.
2. In the org open Application Forms (all). A new form "CoinIT application CI-2026-…" shows Stage Submitted and UsageType DepositOrigination, with one product, a party profile and three "(sample)" records.
3. Open the Lead and press save again, or resubmit. Still one form.
4. Open an In progress application's Lead. It has no form.
(The officer queue will not show it until J2.)
