## Why
The customer submits from the foreign tax screen without seeing what they gave. PRD 3 screen 5 asks for one review page.

## What Changes
- New screen 5 "Review and declare": personal details, address, South African tax and foreign tax, with document thumbnails and statuses.
- An Edit link per section opens that screen. "Save and back to review" returns.
- The declaration and Submit move from screen 4 to screen 5. Submit updates the same Lead (status Submitted) and shows the reference.
- ID number and tax numbers are masked. Missing answers and documents say so, and Submit waits for both documents.
- Foreign tax answers are saved on Next from screen 4, so a resumed application reaches the review. They go in the existing `Application_Answers__c` JSON.
- Editing an earlier screen no longer moves the saved step backwards.
- Thumbnails show photos added in this visit only. After reopening, the review says the photo is saved, without a preview. Anyone with the resume link would otherwise see the full ID number on the photo.

## Capabilities
### New Capabilities
- `application-review`: review, edit and submit of an application.

## Impact
`CoinitApplicationController`, `CoinitDocumentController.status`, `coinitDocument`, `coinitOpenAccount`. No new fields, permissions or back-office changes.

## How you will check it
1. On Open account, fill screens 1 to 4 with made-up details and photos. Press "Next: review". You see every answer, both thumbnails, and the ID and tax numbers masked.
2. Press Edit on "Where you live", change the street, press "Save and back to review". The review shows the new street.
3. Reload the page. You return to the review with the same answers. Both documents show as saved, without a preview.
4. Tick the declaration and press Submit. You see the same CI- reference.
5. In Leads, list "CoinIT applications": exactly one Lead has that reference, with status Submitted.
