## Why
`CoinitApplicationController_Test` failed at 22:20 UTC on 2026-12-12 and passed after 00:00 UTC. Two tests (`startStampsTheStartDay`, `guestSubmitCreatesExactlyOneApplicationFormWithItsRecords`) compare `Date.today()` read as the admin with a date stamped while the code ran as the guest user (`Started_On__c` by Apex, `SubmissionDate` by the flow). `Date.today()` follows the running user's time zone. Between 22:00 and 24:00 UTC, South Africa (UTC+2) is already on the next day, so the two dates differ. The product code is right (each user sees their own day); the tests assumed one shared day.

## What changes
- Tests only, no product code change. In both tests, read "today" inside the same `System.runAs(guestUser())` block as the code under test, so both sides use the same user day. No assertion is weakened or removed.
- New boundary test: make two throw-away users whose time zones are 26 hours apart (`Pacific/Kiritimati`, UTC+14, and `Etc/GMT+12`, UTC-12). Their days always differ, at every hour of the day, so the test always crosses a date line. Start an application as each and assert `Started_On__c` equals that user's own day, and that the two stamped dates differ. This proves the check no longer depends on the clock.
- Checked the other test classes: `Date.today()` in `CoinitDecision_Test`, `CoinitIdentityGate_Test`, `CoinitApplicationStatus_Test` and `CoinitCeoSeed_Test` is read and used by the same admin user as the code, so it is not affected. I will confirm each by reading it, and fix any that mix users.
- Part 2: run `node scripts/smoke/permutations.mjs` against the live site (the CEO pack from dae2202 is deployed) and commit the refreshed `docs/test-report.md`. Any failed permutation is reported as it is, not hidden. Made-up data only; the run removes its own records.

## How you will check it
1. Open the PR. You see only test classes, the OpenSpec change and `docs/test-report.md` changed; no product code.
2. Run `scripts/validate.sh`. You see all Apex tests pass, including the new boundary test.
3. Open `docs/test-report.md`. You see today's run date and a pass count for all permutations, or any failure written out.
4. Nothing changes on the live site for the owner.
