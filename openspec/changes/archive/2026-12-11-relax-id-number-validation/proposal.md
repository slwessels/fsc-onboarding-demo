## Why
Owner decision: ID number validation is too strict. Customers must not be stopped by the date or check digit.

## What Changes
- The apply form and Apex accept any 13 digits as an ID number. Spaces are removed. Anything else shows the current short message.
- The helper text under the field says any 13 digits are accepted.
- The strict reading (date, check digit, citizenship digit) stays in `CoinitIdNumber.parse`. It only feeds the simulated Home Affairs check, which keeps flagging a failing ID with "No record found for this ID number" and leaves the on-file identity check as needed.

## Impact
`CoinitIdNumber`, `CoinitBankController.checkIdNumber`, `coinitOpenAccount` (JS and HTML), Apex tests. No new fields, access or services.

## How you will check it
1. On the apply page, About you, type `123` as the ID number and press Next: you see the message asking for 13 digits.
2. Type `9013329999087` (impossible date), fill in the rest and press Next: you move to Where you live.
3. Finish and press Submit: you get an application reference.
4. In CoinIT Back Office, open that application's ID check panel: it says "No record found for this ID number".
