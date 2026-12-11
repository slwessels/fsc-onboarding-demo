## Why
PRD 5 R3 and R4. The KYC review flow can only approve a form that already has an account, and it makes Savings only. A site applicant (Lead and form, no account) cannot be approved, and a referral does not update the Lead.

## What Changes
- New Apex action `CoinitDecision` holds the work for Approve and Refer, so every scenario has an Apex test. The screen flow `CoinIT_KYC_Review` keeps its screens and identity gate and calls the action. (Screen flows cannot have Flow Tests, so Apex tests are the tests.)
- Approve, site applicant: creates a **Person Account** with the Person Account record type (name, email, mobile, birth date from the party profile, home address). It never uses lead conversion, because the site sets `Lead.Company`. A test proves the result is a person account and no business account is made.
- Approve then links the account to the ApplicationForm and PartyProfile, opens the financial account of the chosen type (Retail Checking gives Everyday, Retail Savings gives Savings), sets form Stage and Lead status to Approved, and creates the banker task to offer an investment product. The balance is the opening deposit, or zero if none.
- Who, when and why: new Lead fields `Decision_Date__c`, `Decision_By__c`, `Decision_Reason__c` (the date allows days-to-open reports), plus the existing logged Task. Officer permission set gets the fields. No guest access changes.
- Existing person account with the same email: nothing is created or changed. The officer sees a screen naming the existing account and is asked to resolve it first (Refer, or clear the clash).
- Refer: form On Hold, product line Need More Info, Lead Under review, reason stored and logged. No account.
- Thandi Mokoena (account, no Lead) still works: her account is reused, and Lead steps are skipped.
- Any failure rolls back everything and shows an error screen.

## Capabilities
### New Capabilities
- `officer-decision`: approve and refer a reviewed application.

## Impact
`CoinIT_KYC_Review`, new `CoinitDecision` and test, three Lead fields, `CoinIT_Bank_Demo` permission set.

## How you will check it
1. Submit an application on Open account with the demo ID (ends 9999) and a made-up email. In the CoinIT Onboarding app, open it from the KYC queue, choose Approve, add a note and press Next. You see "Approved" with the account number.
2. Open the new Account: it is a Person Account. It has an Everyday or Savings financial account with a zero balance, and a banker task "Offer an investment product".
3. Open the Lead: status Approved, with decision date, officer and reason filled in.
4. Submit another, choose Refer with a reason. The form is On Hold, the Lead is Under review, the customer status is Need More Info, and no account exists.
5. Submit a third with the email of an existing person account and press Approve. You see a stop screen naming that account, and nothing is created.
