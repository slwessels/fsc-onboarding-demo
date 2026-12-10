# CoinIT bank demo (Salesforce) - rules for anyone working on this repo

Fictional bank, Experience Cloud (LWR) site plus back office. Demo only. Read README.md first.

## Hard rules
- Made-up data only. No real people, no real South African ID numbers, no real tax numbers. Demo ID numbers end 9999, 9998 or 9997 (see CoinitHomeAffairsMock).
- Never print, commit or ask for passwords, tokens, usernames of the org, consumer keys or login links. The org alias `fsc-demo` is already logged in on this machine. Do not run `sf org login`.
- Do NOT deploy to the org or publish the site. Check with `scripts/validate.sh` (check-only deploy plus all Apex tests; it does not change the org, so several jobs can run it together). The factory deploys from `dev` after merge.
- Do not edit or deploy `sites/` or `networks/` (they hold org-specific values).
- Work on your job's branch, open a PR to `dev`. Never push to `main`.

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
