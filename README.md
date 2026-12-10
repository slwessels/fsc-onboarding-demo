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

## Not done yet
- Agentforce chat on the pages.
- No spam protection on the public application form.
