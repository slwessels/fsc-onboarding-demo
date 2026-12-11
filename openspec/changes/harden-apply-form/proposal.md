## Why
Known gaps on the apply form: only the page checks that the two photos exist, a late change can be lost while a screen saves, location lookup can hang or overwrite typed text, a placeholder address can cause a false Mismatch, a lost reply to start makes a second Lead, and resume has no limit on bad tries.

## What Changes
1. Submit refuses on the server if the ID photo or proof of address is missing ("Please add ...").
2. While a screen saves or a photo is shrunk or uploaded, Back, Next and the fields are disabled. Next waits for a re-take to finish. A failed upload of a new photo shows a clear message, and a late reply can no longer mark a newer photo as saved.
3. "Finding an address" stops after 10 seconds, even if the browser prompt is ignored, and the fields stay editable.
4. If the customer already typed an address, the lookup asks "Replace it?" first. "No, clear it" clears only what the lookup filled and puts back what was there.
5. A proof of address added before the address is typed stores no address read (not the placeholder). Saving the address then fills it in, so there is no false Mismatch.
6. `start` takes a random key made by the page. A repeat with the same key returns the same Lead and reference and creates no second one. Only a hash of the key is stored (new field `Start_Key_Hash__c`).
7. Resume: a bad link opens the application stored in this browser, with a plain message. After 5 wrong codes for one application (counted on the Lead, no IP), resume is paused for 15 minutes (new fields `Resume_Fail_Count__c`, `Resume_Fail_At__c`).

Not done on purpose: PDFs, deleting the draft object, resume email, wider guest access. No permission set change: the new fields are written in system mode only.

## Capabilities
### New Capabilities
- `application-hardening`: server checks, locked saving, location rules, idempotent start, resume limits.

## Impact
`CoinitApplicationController`, `CoinitDocumentController`, `CoinitAddressMock`, `coinitOpenAccount`, `coinitDocument`, `coinitAddress`, three new Lead fields, tests, README. Old ill-formed placeholder reads already saved are treated as "not read".

## How you will check it
1. On Open account, fill About you and Where you live, add photos, go to review. Press Next and watch: Back, Next and fields are greyed while "Saving…" shows. You see no way to change a field mid-save.
2. On Where you live, type a street, then press "Use my current location" and Continue. You see "Replace it?". Choose keep: your text stays. Choose replace then "No, clear it": your text comes back.
3. Press the location button and ignore the browser prompt. After 10 seconds you see "We could not use your location" and can type.
4. Add the proof of address before typing the address, then type it and press Next. In back office the ID check shows address "match", not "mismatch".
5. Open `/open-account#resume=CI-2026-000000.<wrong code>` in a browser that has a saved application. You see "That link did not work. We opened the application saved in this browser."
