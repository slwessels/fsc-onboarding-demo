# Smoke test of the live site

Drives a headless Chrome as a guest through the account application, with made-up data. The `approve`, `refer` and `thandi` runs then act as the officer, through the Apex the review page and flow call.

    node scripts/smoke/smoke.mjs                 # happy, resume, mismatch, approve, refer and thandi runs, then cleanup
    node scripts/smoke/smoke.mjs --only refer    # one run: happy, resume, mismatch, approve, refer or thandi
    node scripts/smoke/smoke.mjs --only invest   # sign in as the demo customer Thandi Demo and walk /invest (only on request)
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

## Invest walk (`--only invest`)

Not part of the default run. It needs the demo customer (`scripts/2-demo-customer.apex`) and her password in
`~/.coinit-demo-customer-pw` (mode 600). The password is read only when it is typed, as keystrokes, into the login page's
password field. It is never in an argument, environment variable, log, error or report: every message from this walk
has the password and login name taken out. The login screenshot is taken before anything is typed, and a failure
screenshot is taken only after the login fields are emptied. The login name is read from the org at run time and is never printed.

Steps, each reported PASS or FAIL with a full-page screenshot path (kept in a `coinit-smoke-invest-<run>-*` temp folder):
`login-gate` (a guest on /invest is sent to /login), `login`, `choose` (R500, Rainy day, Balanced, Salary, SARS No,
PEP No and No), `review` (the summary matches), `confirm` ("Request received"), `case` (the org has exactly one new
investment request Case from the demo customer, with those answers) and `cleanup`.

It makes one Case. The site's investment Case has no email on it, so it cannot be found by a `zzdemo.` email.
Instead the cleanup deletes that one Case by Id, after the org confirms it was made by the demo customer, after this run
started, with the subject `CoinIT demo investment request: ...`. If it finds more than one (two runs at once), it deletes
none and fails. It then compares the counts from before the run (all Cases; the demo customer's Cases; tasks and
emails on them) and fails if any differ. Ctrl-C still runs this cleanup. No application, Lead or other Case is touched.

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
