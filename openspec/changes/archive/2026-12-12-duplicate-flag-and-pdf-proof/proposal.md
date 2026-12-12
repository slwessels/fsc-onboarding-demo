## Why
Owner decisions 2026-12-12. A repeated email should be flagged for the officer, not block the customer. Customers also hold proof of address as a PDF (bank statements, bills), so PDF must be accepted.
This is a legitimate spec change by the owner, not a weakening of a test or control.

## What Changes
- Duplicate email: when an application is saved (About you) and again at submit, Apex looks for another Lead with the same email (case-insensitive). If found it sets `Possible_Duplicate__c` and `Duplicate_Of__c` (plain text, the other Lead's CI- reference) on the Lead. The customer sees nothing different and nothing is blocked or merged.
- The check runs in system mode inside Apex and returns nothing to the page, so guest access is not widened.
- The flag is copied to the Application Form (new fields of the same names) by the existing create-form flow, and shown as a "Possible duplicate of CI-xxxx" banner on the officer page (`coinitIdCheck` panel, which sits on the review page and the Lead page). The KYC queue gets the two columns.
- PDF: the ID document and the proof of address accept PDF as well as JPG and PNG, up to 10 MB. The page cannot shrink or preview a PDF, so it shows a file icon and the name. The simulated address read treats a PDF like an image (a name containing `mismatch`, such as `mismatch.pdf`, still gives a different address). The officer panel opens the PDF. Text files and other types are still refused, and the size check stays.
- Tests and `scripts/smoke/permutations.mjs`: #14 now expects a PDF to be accepted and other bad files refused; #16 expects the second application to be flagged; new permutations for a PDF proof and for `mismatch.pdf`.

## Capabilities
### New Capabilities
- `duplicate-flag`: flag, not block, a repeated email.
- `pdf-documents`: PDF accepted as a document.

## Impact
`CoinitApplicationController`, `CoinitDocumentController`, `CoinitIdCheckController`, `coinitDocument`, `coinitIdCheck`, Lead and Application Form fields, flow `CoinIT_Create_Application_Form`, KYC queue view, permission sets (officer read of the new fields only; no guest change), tests, smoke scripts, README.

## How you will check it
1. Submit one application, then a second with the same email in different letter case. The second goes through as normal with no warning to the customer.
2. In CoinIT Back Office open the second in the KYC queue: you see "Possible duplicate of CI-..." on the review page and in the ID check panel, and the queue has the two new columns. The first application shows no banner.
3. On a new application add a PDF as the proof of address: you see a file icon and its name, and Next works. A `.txt` file is refused.
4. Open that application as an officer: the proof opens as a PDF. A PDF named `mismatch.pdf` shows a Mismatch in the address check.

## Amendment (owner decision, same day)
The PDF limit is 1.5 MB, not 10 MB: a larger file does not fit the 6 MB Apex heap of one upload call. The message names the limit and says to use a smaller PDF or a photo. Chunked upload is a later job.
