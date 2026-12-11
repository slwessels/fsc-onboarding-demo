## Why
Back office has no Application Form for a submitted application, cannot compare the proof of address with what was typed, and a submitted Lead still shows Status New (PRD 3, M5).

## What Changes
- Submit creates one Application Form with `LeadId` set (Stage Submitted, usage Onboarding, submission date), in our own Apex. The Lead row is locked first, so there is never a second one. If the form cannot be saved, the submit fails as a whole. The inactive flows are not touched.
- Submit also sets the standard Lead `Status` to `Submitted`. `Application_Status__c` stays `Submitted`. No value-set or org setting change: the field accepts the value from Apex.
- `coinitIdCheck` gains an address check: typed address next to the simulated address read from the proof, with a match or mismatch badge, the proof type and date, and the proof photo beside the ID photo and the simulated Home Affairs portrait.
- New record page `CoinIT_Application_Record_Page` with that panel, assigned to Application Form in the CoinIT Back Office app only, plus an Application Forms tab. Existing Application Form pages are not changed.

## Capabilities
### New Capabilities
- `back-office`: Application Form on submit and the back-office checks.

## Impact
`CoinitApplicationController`, `CoinitIdCheckController`, `coinitIdCheck`, a flexipage, the back-office app, README. No new fields and no new access for guests or customers.
Applications submitted before this change get no Application Form. Their Lead panel still works.
Outside the app CoinIT Back Office, an Application Form keeps its current page and does not show the panel.

## How you will check it
1. Apply on Open account with made-up details and photos, then Submit. In CoinIT Back Office, the Lead shows Status Submitted.
2. Open Application Forms. Exactly one new form (Stage Submitted) links to that Lead.
3. Open the form. You see the typed address beside the simulated read address with a Match badge, and the proof photo beside the ID photo.
4. Apply again with a proof file named `mismatch.jpg`. The panel shows a Mismatch badge, on both the Lead and the form.
