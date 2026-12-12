# Smoke test of the live site

Drives a headless Chrome as a guest through the account application, with made-up data. The `approve`, `refer` and `thandi` runs then act as the officer, through the Apex the review page and flow call.

    node scripts/smoke/smoke.mjs                 # happy, resume, mismatch, approve, refer and thandi runs, then cleanup
    node scripts/smoke/smoke.mjs --only refer    # one run: happy, resume, mismatch, approve, refer or thandi
    node scripts/smoke/smoke.mjs --sweep         # run scripts/apex/reset-demo.apex: delete every zzdemo. record a broken run left behind, restore Thandi
    node --test scripts/smoke/*.test.mjs         # the script's own tests; no browser or org

Needs Node 22, a Chrome (Playwright's copy in `~/.cache/ms-playwright`, or one on PATH, or set `CHROME`) and the
`sf` command logged in to the org (`SF_ORG`, default `fsc-demo`). No npm packages. `BASE_URL` points at another
site. It exits non-zero on any failure and prints the path of a screenshot.

It writes real records in the demo org, with the email `zzdemo.<run>.<name>@example.com`, and removes that run's
records at the end with `scripts/apex/reset-demo.apex` (Leads, forms, profiles, person accounts, financial accounts, tasks; never `zzseed.`).
`approve` checks the person account, zero balance and banker task, and the agent answer before and after. `thandi` approves and refers
Thandi Mokoena with a reset in between, so it changes her record and puts it back. The back-office result is read with the Apex method behind the ID check
panel, run as the logged-in admin.

Not checked: clicking the officer screens in Salesforce (the smoke test runs the Apex behind them), the camera, the phone's own location prompt (the position here is faked), how the back-office page
looks, signed-in customers, the email itself arriving (the happy run only checks that one was queued, or that none was while the switch is off), and the 30-day cleanup.

## Permutation test

    node scripts/smoke/permutations.mjs                 # 16 awkward applications, officer approve and refer, cleanup, then docs/test-report.md
    node scripts/smoke/permutations.mjs --only badid,resume   # some of them; no officer step, no report unless --report <path>
    node scripts/smoke/permutations.mjs --sweep         # delete every zzdemo. record a broken run left behind

Same needs as the smoke test. It uses made-up details and made-up generated images (a 16 MB file, a PDF and a text file renamed .jpg for the refusal checks).
After each application it reads what landed in the org as the admin: Lead status, Application Form count, reference format, WhatsApp and tax fields, photos stored. Only the masked ID is read out, and
all output and the report mask any 13-digit number. Text after the `notes` marker in `docs/test-report.md` is kept when the report is rewritten. It exits non-zero on any FAIL.
A failing run saves a screenshot in the temp folder; it can show the made-up demo ID as typed on screen 1, so delete it after looking.
If the page changes, fix the selectors in `permutations.mjs`: a failing run is a real finding until proven to be a selector change.
