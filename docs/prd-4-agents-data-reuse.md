# PRD 4: chat agents and re-use of onboarding data

Fictional demo for a panel. Made-up data only. Assumes South African citizens only.

## Goal
Show that a customer who opened an account is not asked for the same details again when they apply to invest.
The agent asks for consent, then shows what is on file, what is out of date and what is still needed.

## Rules for both agents
- Never ask for an ID number, tax number, account number or password in chat. Tax numbers use the consent-based simulated lookup.
- No advice, product choice, rates or predictions. Say so, then offer a licensed adviser.
- Wanting to apply or invest starts intake. It does not go straight to a person.

## Milestone 1: on-file lookup (Apex)
- An invocable action returns, for one customer, only the names of items and their state: on file, out of date, needed. Never return values.
- Identity check inside the lookup: application reference and email must both match. A wrong pair gives the same answer as no record. This is a demo-level check; say so in the demo notes.
- Record the consent to re-use, with its time and wording version. No consent, no lookup.
- Proof of address is out of date after 90 days.
- A guest can create a Lead with any email. The plan must say how the lookup and the invest page avoid trusting such a record for a different person.
- Items: name and contact, identity check, tax residency, tax number permission, proof of address, source of funds, public official answers, goal, risk level, monthly amount.
- Tests use `System.runAs` and cover wrong details, no consent and out-of-date proof.

## Milestone 2: agents as source
- Retrieve `Customer_Onboarding_Assistance` and `Customer_Investment_Assistance` into the repo. Retrieval only; do not deploy, publish or activate.
- Onboarding agent: South African smart ID or green ID book, selfie check, proof of address (bank practice, under 3 months), source of income and funds, purpose of account, FATCA/CRS self-certification.
- Investment agent: also proof of bank account, source of funds, public official questions, and before advice the financial situation, product experience and objectives.
- Tax-free savings: R46 000 per tax year from 1 March 2026, R500 000 lifetime, 40% tax on excess.
- The investment agent calls the milestone 1 action after consent, in place of the simulated record in its draft.
- Validate the bundles with a check-only command. Report the exact owner steps to publish, activate and give the agent user the new permission set.

## Milestone 3: demo
- A demo script of at most 10 steps and a reset script for the made-up customer.

## Not in this PRD
Chat deployments and chat on the pages (owner steps in Setup), real identity verification, document reading, spam protection.
