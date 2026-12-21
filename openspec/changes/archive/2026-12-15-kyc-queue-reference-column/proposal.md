## Why
The Application Reference (CI-...) column on the KYC queue looks empty. Checked in the live org: the list view has the column second after Name, and the officer can read the field. The cause is data: 36 of the 38 queued forms were made before the field existed and have no reference. Sorting cannot be set in list view metadata, so the owner chose to backfill (2026-12-15, this one purpose, overriding the no-data-change limit).

## What Changes
- New Apex class `CoinitRefBackfill` and script `scripts/13-backfill-queue-references.apex`. It fills `Application_Ref__c` on queued forms (Submitted, In Review, On Hold; deposit origination) that have none.
- Reference format is the one new applications use (`CoinitBankController.newReference()`, CI-year-six digits). A form with a Lead copies the Lead reference when no other form has it. Every new value is checked against all Leads and forms, so none clashes.
- Writes only `Application_Ref__c`. Skips forms that already have one, and AF-00000965 and AF-00000966. Safe to run again.
- The script starts as a dry run (counts only). The supervisor sets `apply = true` after merge and reports how many forms changed.
- No list view, permission or guest change.

## Capabilities
### Modified Capabilities
- `kyc-officer-screen`: every queue row has a reference.

## Impact
New class, test class, script. No change to the list view or permission sets.

## How you will check it
1. After the supervisor has run the script, open CoinIT Onboarding, KYC queue, and reload.
2. Column 2 is Application Reference and every row shows a CI-... value.
3. AF-00000965 and AF-00000966 look the same as before (AF-00000965 stays blank, AF-00000966 keeps CI-2026-510400).
