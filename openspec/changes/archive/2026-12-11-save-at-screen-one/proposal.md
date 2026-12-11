# Save the application at the end of screen 1

## Why
PRD 3 M1. Today nothing is saved until the end, so no reference exists early and photos cannot attach during the journey.

## What changes
- New `CoinitApplicationController` (`without sharing`, explicit system mode): start, update, resume, submit.
  A guest can only change a record by giving its reference and its random resume code.
- Finishing screen 1 creates a Lead with `Application_Status__c` = In progress and shows CI-2026-nnnnnn.
  Screen 2 and submit update the same Lead.
- Resume code: random 256 bits, stored only as a SHA-256 hash, kept in the browser. Copyable link
  `.../open-account#resume=<ref>.<code>` (fragment, so it is not sent to the server in the URL). It opens the first unfinished screen.
- Resume never returns the full ID number, only a masked one.
- A signed-in customer also gets their own latest In progress application on any device.
- Email of the link: code behind the `Coinit_Switch__c` custom setting. No record means off.
- `CoinitApplicationCleanup` (schedulable batch) deletes In progress applications not saved for 30 days.
  `scripts/7-schedule-cleanup.apex` schedules it daily.
- The page no longer uses `Application_Draft__c`. The one-shot submit method is no longer callable from the site.
- Guest and customer permission sets get access to the new class only. No new object or field access for guests.
- Back office: a Lead list view "CoinIT applications".

## Not in scope
Application Form creation, address screen, moving documents, deleting the old draft metadata, PRD 4 files.

## How you will check it
1. Open Open account, fill screen 1 with made-up data (ID 9004129999085) and press Next. You see a CI-2026- reference and a resume link.
2. In the back office open Leads, list "CoinIT applications". You see that reference with status In progress.
3. Copy the link, open it in a private window. You land on South African tax with the same reference.
4. Finish and submit. The same Lead now shows Submitted. No second Lead exists.
