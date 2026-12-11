# CoinIT bank demo site

CoinIT is a **fictional** South African bank, built to show a modern digital onboarding journey on Salesforce: a public website (Experience Cloud, LWR), a multi-step application with simulated tax, Home Affairs and document checks, and a back-office view. Everything is made up. It is not a real bank, is not affiliated with any real bank, and offers no financial services. Do not enter real personal details.

| Page | URL | Component | Access | Saves |
| --- | --- | --- | --- | --- |
| Home | `/` | `coinitHome` | Public | nothing |
| Open account | `/open-account` | `coinitOpenAccount` | Public | Lead |
| Invest | `/invest` | `coinitInvest` | Requires login | Case |

## Working on it (dev factory)
Jobs branch from `dev`. Check a change with `scripts/validate.sh` (does not change the org). After merge to `dev` the owner runs `factory deploy coinit`, which deploys from `dev` and publishes the site. `main` is only updated by the owner's release PR. See CLAUDE.md.

## Release
    sf project deploy start -o fsc-demo --dry-run
    sf project deploy start -o fsc-demo --test-level RunSpecifiedTests --tests CoinitBankController_Test
    sf community publish --name "CoinIT Bank" -o fsc-demo

## New org
Create the site before deploying its pages:
    sf community create --name "CoinIT Bank" --template-name "Build Your Own (LWR)" --url-path-prefix coinit -o <org>
Check the site folder name matches (`sf org list metadata -m DigitalExperienceBundle -o <org>`).
`networks/` holds an email sender address that may need changing for another org.

## Pull changes made in Experience Builder
    sf project retrieve start -o fsc-demo -m DigitalExperienceBundle:site/CoinIT_Bank1

## Access (run in order in a new org, after the first deploy)
    sf apex run -f scripts/1-admin-role.apex          # admin needs a role to own customer accounts
    sf apex run -f scripts/2-demo-customer.apex       # test customer
    sf apex run -f scripts/3-assign-access.apex       # guest and customer permission sets
    sf apex run -f scripts/4-send-password-email.apex

Live at https://test9.my.site.com/coinit

## On-file lookup (demo notes)
The invocable action `CoinIT: what is on file` (`CoinitOnFileLookup`) takes an application reference, an email and a consent flag. It answers `OK`, `CONSENT_NEEDED` or `NO_MATCH`, with item names that are on file, out of date or needed. It never returns a value.

Consent wording, version `reuse-v1-2026-12` (the agent must show it and pass `true` only if the customer agrees):

> I agree that CoinIT may use the details and documents I gave when I applied for my account for this investment application.

Limits of the demo:
- The identity check is demo level: reference plus email. There is no rate limit, and the reference is six random digits.
- Consent is trusted from the caller. The Lead keeps the latest consent, not a history.
- A converted Lead gives `NO_MATCH`, so leave the demo customer's Lead unconverted.
- "On file" means received from the applicant, not verified by the bank.
- Proof of address age is counted from the upload date (out of date after 90 days); the document's own date is not read.
- Investment answers are always asked again: they are saved on a Case, which has no link to an application reference.
- The permission set `CoinIT_Bank_OnFile` is for the agent user. It is not assigned by the deploy. Never give it to the guest user.

Check it in Developer Console, Execute Anonymous (use your own made-up reference and email):

    CoinitOnFileLookup.Request r = new CoinitOnFileLookup.Request();
    r.applicationReference = 'CI-2026-000000';   // the reference shown after you applied
    r.email = 'demo.applicant@example.com';      // the email on that application
    r.consentToReuse = true;                     // false gives CONSENT_NEEDED
    CoinitOnFileLookup.Result res = CoinitOnFileLookup.lookup(new List<CoinitOnFileLookup.Request>{ r })[0];
    System.debug('Status: ' + res.status);
    System.debug('On file: ' + res.onFile);
    System.debug('Out of date: ' + res.outOfDate);
    System.debug('Needed: ' + res.needed);

## Not done yet
- Agentforce chat on the pages.
- No spam protection on the public application form.
