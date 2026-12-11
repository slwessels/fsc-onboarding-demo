## Why
PRD 3, M6: before the demo we need a repeatable proof that the live site works, and a script for presenting it.

## What Changes
- `scripts/smoke/`: a Node script with no npm dependency. It drives the Chrome already on the machine, as a guest, with made-up data: happy, resume and mismatch runs.
- Back-office results are read with the same Apex method the ID check panel uses. Each run deletes its own `zzdemo.` Leads and Application Forms.
- `docs/demo-script.md`: a 10 minute walkthrough.
- Real bugs the runs find are fixed with tests, each in its own small PR.

## Impact
No product change in this change. The script writes and then deletes its own records in the demo org. It does not test the camera, the real location prompt or how the back-office page is drawn.

## How you will check it
1. Run `node scripts/smoke/smoke.mjs`. You see PASS for the happy, resume and mismatch runs, then the cleanup.
2. Follow `docs/demo-script.md` on the live site. Each step shows what the script says the audience sees.
