# Smoke test of the live site

Drives a headless Chrome as a guest through the account application, with made-up data.

    node scripts/smoke/smoke.mjs                 # happy, resume and mismatch runs, then cleanup
    node scripts/smoke/smoke.mjs --only resume   # one run: happy, resume or mismatch
    node scripts/smoke/smoke.mjs --sweep         # delete every zzdemo. record a broken run left behind
    node --test scripts/smoke/*.test.mjs         # the script's own tests; no browser or org

Needs Node 22, a Chrome (Playwright's copy in `~/.cache/ms-playwright`, or one on PATH, or set `CHROME`) and the
`sf` command logged in to the org (`SF_ORG`, default `fsc-demo`). No npm packages. `BASE_URL` points at another
site. It exits non-zero on any failure and prints the path of a screenshot.

It writes real records in the demo org, with the email `zzdemo.<run>.<name>@example.com`, and deletes that run's
Leads and Application Forms at the end. The back-office result is read with the Apex method behind the ID check
panel, run as the logged-in admin.

Not checked: the camera, the phone's own location prompt (the position here is faked), how the back-office page
looks, signed-in customers, the resume email, and the 30-day cleanup.
