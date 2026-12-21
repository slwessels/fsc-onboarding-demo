Owner answers (2026-12-21): line 7 yes, default page in every app. Line 11: no org data is changed, the owner decides about the contact details.

- [x] `getView`: display fields only, plus tests (new fields, blank values, masked ID and tax number, verdict unchanged)
- [x] `coinitApplicantDetails`: ID capture and Personal details cards
- [x] `CoinIT_KYC_Application`: cards under the panel; record details and related lists below the flow
- [x] Desktop default for Application Form
- [x] CoinIT Back Office: its own page setting beats the org default, so it now points to `CoinIT_KYC_Application` too (not in the proposal; needed for "every app")
- [x] README and demo script link
- [x] `scripts/validate.sh` (2026-12-21: 186 of 186 tests pass, check only)
- [ ] Independent critic
- [ ] Owner deploys and checks the screen (after PR 29)
