## Why
The smoke test covers three clean journeys. The owner wants to know what the live guest site does with the awkward ones: odd IDs, odd files, every tax answer, repeat emails, resume. Nobody has run them all, so bugs may be hiding.

## What Changes
- New `scripts/smoke/permutations.mjs`. It drives the live guest site with 16 permutations (more than 12 applications) using made-up data and made-up generated images. Each has an expected outcome and a checked actual outcome.
- After each run it reads what landed in the org as the admin (Lead status, number of Application Forms, reference format, flags, masked ID). Output never holds a full ID number, resume code or org link.
- It then approves one application and refers another through the officer Apex, and deletes every record it made (email prefix `zzdemo.`) with the existing reset script.
- It writes `docs/test-report.md`: a table of every permutation with expected, actual, pass or fail, and any bug.
- Clear, small bugs found get a small fix with an Apex or script test. Others are listed in the report and as leftovers.
- Own tests for the pure parts (permutation table, report writer, masking), run with `node --test`.

No change to guest access, permissions, `sites/` or `networks/`. No deploy: the live site is checked as it is, and the report says which dev changes it holds.

## Capabilities
### New Capabilities
- `demo-permutation-tests`: a repeatable run of awkward applications on the live site, with a written report.

## Impact
`scripts/smoke/` (new file, additions to `org.mjs` and `lib.mjs`, README), `docs/test-report.md`. It writes and deletes `zzdemo.` records in the demo org.

## How you will check it
1. Run `node scripts/smoke/permutations.mjs`. You see one PASS or FAIL line per permutation (16), then the approve and refer lines, then a cleanup line with zero records left.
2. Open `docs/test-report.md`. You see a table with expected, actual, pass or fail for each permutation, and a list of bugs found.
3. Search the report and the output for a 13-digit ID. You find none, only `*********9085` style masks.
4. In Leads, search for email starting `zzdemo.`. You find none.
