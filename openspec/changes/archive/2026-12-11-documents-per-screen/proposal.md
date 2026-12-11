## Why
Guests cannot upload documents. Documents are also asked for after submit, not on the screens they belong to.

## What Changes
- Fix the guest upload. Proven by `runAs` guest tests: the Lead lookup ran in user mode so a guest matched nothing, and behind it a guest could not create the File or the link.
- A reusable document component (`coinitDocument`) with thumbnail, re-take, size and type checks, and shrinking before upload.
- ID photo on screen 1. It is held on the device and sent once Next has created the application.
- Proof of address (bill, bank statement or lease, dated within 3 months) with a simulated address check. It plugs into screen 2 with one tag.
- Upload is authorised by reference and resume code, not reference and email.
- Re-take replaces the earlier file. Abandoned uploads go with the 30-day cleanup.
- Found while building: a guest cannot see a File again after creating it, even in system mode, so photos are stored as Attachments on the Lead and the ID check panel reads them.
- The old "Add your documents" box after submit is removed.

## Capabilities
### New Capabilities
- `application-documents`: documents attached to an unfinished application.

## Impact
`CoinitDocumentController`, a simulated read in the address mock, new Lead fields, `coinitDocument`, a few lines in `coinitOpenAccount`. Address fields (M2) are not edited.

## How you will check it
1. Open Open account signed out, answer Yes, fill About you and add an ID photo. You see a thumbnail and a Re-take button.
2. Press Next. The photo uploads without an error and you get your reference.
3. Go Back. The screen says your ID photo is saved and offers Re-take.
4. On screen 2 (Where you live), add a proof of address. You see a thumbnail and an address labelled "simulated".
5. In back office, open the Lead. The ID check panel shows the photo and lists one ID document (and one proof of address if added).
