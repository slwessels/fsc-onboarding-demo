## Why
The owner tested the officer KYC screen on a fresh application (AF-00000965, ref CI-2026-922931). Three problems: the officer cannot find an application by its CI reference, the screen shows the red error "Apex methods that are to be cached must be marked as @AuraEnabled(cacheable=true)", and the ID check panel (photo, proof of address, Home Affairs result) does not show.

## What Changes
- Cause of the error: `coinitIdCheck` uses `@wire` on `CoinitIdCheckController.getView`, which is `cacheable=false` because it reads files and Home Affairs data per view. The component will call it imperatively (`connectedCallback`) instead. The Apex stays `cacheable=false`. No Apex logic change.
- New Application Form field `Application_Ref__c` (text, the CI reference), copied from the Lead by the existing create-form flow, readable by the same permission set as the duplicate fields.
- KYC queue list view in the repo: Name, Stage, Created Date (already added by hand in the org), plus the CI reference, then the two duplicate columns. The list search box searches the shown text columns, so the reference is searchable there.
- The ID check panel shows the CI reference prominently at the top (read from the Lead, so it also works for forms made before this change).
- The panel layout becomes two columns: left, the uploaded ID photo and proof of address; right, the captured details against the Home Affairs result with match or mismatch marks, and the address check. It stacks on a narrow screen. It sits above the Decision form (already first in the main region; kept).
- Tests: Apex test that the form gets the reference; Jest-free, so layout is checked with a headless screenshot on the org.

## Capabilities
### New Capabilities
- `kyc-officer-screen`: officer finds an application by CI reference and sees the ID check side by side.

## Impact
`coinitIdCheck` (js, html, css), `CoinIT_Create_Application_Form` flow, `ApplicationForm.Application_Ref__c`, `CoinIT_Bank_Demo` permission set, KYC queue list view, tests. No guest access change, no `sites/` or `networks/` change. Forms made before this change have an empty column until a backfill script is run by the supervisor (listed as leftover).

## How you will check it
1. Open the CoinIT KYC Queue in CoinIT Back Office: columns Name, Stage, Created Date and Application Reference are shown for a new application.
2. Type the CI reference (for example CI-2026-922931) in the list search box: the application is found.
3. Open the application: no red error. The ID check panel shows the reference at the top, above the Decision form.
4. In the panel, the uploaded ID photo and proof of address sit on the left, and the typed details, Home Affairs result and match or mismatch marks sit on the right.
