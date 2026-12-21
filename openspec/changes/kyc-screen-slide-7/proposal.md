## Proposal: KYC screen back to slide 7, address check per field
1. What: header (highlights panel) shows Application Form number, Lead, Stage, Submission Date only (new compact layout `CoinIT_KYC_Header`, assigned to Application Form; today the SYSTEM default also shows Account and Opportunity).
2. What: ID check panel drops what slide 7 does not have (simulated portrait card, Mobile/WhatsApp/Documents footer), shows each file name as a link, and ticks the ID number, date of birth, gender and citizenship rows when both sides are equal (display only).
3. What: address check becomes one row per field (Street, Suburb, City, Province, Postal code), typed vs read (simulated), a tick per row; overall "✓ Match"/"✗ Mismatch" and the Proof type line stay.
4. Unchanged on purpose: verdict text, `matches`, `addressResult` (the approve gate `CoinitIdentityGate` and the smoke test read them), duplicate flag, KYC flow, Apex method signature.
5. Files: `CoinitIdCheckController.cls` (+`addressRows`, ticks on equal info rows), `CoinitIdCheck_Test.cls`, `lwc/coinitIdCheck` (html, js, css), `objects/ApplicationForm` (compact layout + assignment), README line.
6. Check: `scripts/validate.sh` (check-only deploy + all Apex tests); new tests for per-field rows (match, mismatch, blank field, read that cannot be split) and for ticks; visual check after the owner deploys, on AF-00000976.
7. Risk: the compact layout assignment is org-wide for Application Form (only CoinIT uses it in this demo org) [LOW].
8. Risk: the read address is stored as one joined string; rows are split from it. If it cannot be split cleanly, rows show "Not read separately" and the full read is shown below; the overall result is unchanged.
9. Risk: slide 7 itself is not in the repo; the task's description of it is the reference.
10. Not done: no deploy, no publish, no merge, nothing in `sites/`, `networks/` or `main`. Synthetic data only.
