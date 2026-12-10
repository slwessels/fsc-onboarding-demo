# CoinIT bank demo (Salesforce) - rules for anyone working on this repo

Fictional bank, Experience Cloud (LWR) site plus back office. Demo only. Read README.md first.

## Hard rules
- Made-up data only. No real people, no real South African ID numbers, no real tax numbers. Demo ID numbers end 9999, 9998 or 9997 (see CoinitHomeAffairsMock).
- Never print, commit or ask for passwords, tokens, usernames of the org, consumer keys or login links. The org alias `fsc-demo` is already logged in on this machine. Do not run `sf org login`.
- Do NOT deploy to the org or publish the site. Check with `scripts/validate.sh` (check-only deploy plus all Apex tests; it does not change the org, so several jobs can run it together). The factory deploys from `dev` after merge.
- The supervisor (the owner's Claude session, not a worker) approves job questions that stay inside these rules, deploys from `dev`, and releases `dev` to `main` by PR after a smoke check passes. Owner lifted the no-self-approval and no-main rules for THIS repo only (2026-12-10). Workers still never push to `main` themselves, and still ask the supervisor when a job needs a secret, a paid service, real personal data, a change outside this repo, or anything that weakens a test or control.
- Do not edit or deploy `sites/` or `networks/` (they hold org-specific values).
- Work on your job's branch, open a PR to `dev`. Never push to `main`.
- Merging into `dev` is allowed (owner decision 2026-12-10, demo repo) once ALL hold: `scripts/validate.sh` passes, an independent critic subagent gives PASS on the exact head sha, and the PR touches nothing in the hard rules above. Merge with `--match-head-commit`. Never weaken a test or a rule to get a pass.
- Plans for the onboarding-journey work (PRD 3) are pre-approved by the owner. If the task says so, write the proposal, then continue without asking. Still ask if the job needs a secret, a paid service, a real person's data, or a change outside this repo.

## Supervisor (PRD 4 jobs only)
For jobs from `docs/prd-4-agents-data-reuse.md`, a supervisor approves the plan and the merge in place of the owner.
- The supervisor is a fresh subagent that did not write any of the work. It reads and judges; it never edits, commits or merges.
- Plan: write the proposal, then give the supervisor the PRD, this file and the proposal. Build only after `PLAN PASS`.
- Merge: after `scripts/validate.sh` passes and the critic gives PASS, the supervisor checks the diff against the approved plan. Merge only after `MERGE PASS <full head sha>`, with `--match-head-commit`.
- Post both verdicts, with reasons, as comments on the PR.
- Two FAILs on the same step: stop and ask the owner.
- Always ask the owner, whatever the supervisor says: any change to this file, a test, a validation script or a permission that gives more access; any new access for guests; secrets; real personal data; a paid service; org settings; `sites/` or `networks/`; anything outside this repo; `main`.

## Things learned the hard way
- A guest (not signed in) cannot read the records it creates. Make values in Apex, return them, never read them back.
- Do not pass a list of custom Apex classes from a page to Apex for guests: send JSON text and parse it.
- The site theme forces link and button colours. Use `!important` on button fills and link colours in our components.
- Guests and users need field access in a permission set, even for standard fields such as Lead.MobilePhone.
- After deploying a page change the live site needs `sf community publish`. A browser tab open before that runs the old page.
- Tests run as the admin, so use `System.runAs` for guest and customer behaviour.
- Mock services (tax lookup, Home Affairs, address) must say "simulated" on screen and never call out.

## Tests
Every Apex change needs a test class that passes in `scripts/validate.sh`.
