# Add the on-file lookup (PRD 4, milestone 1)

## Why
A customer who opened an account should not be asked for the same details again when they apply to invest.
The agents (milestone 2) need a safe way to learn which items the bank already has, without seeing any value.

## What changes
- New `CoinitOnFileLookup` Apex class with one invocable action. Inputs: application reference, email, consent to re-use (true/false).
- Output: a status (`OK`, `CONSENT_NEEDED`, `NO_MATCH`) and three lists of item names: on file, out of date, needed. Never a value, record Id, date or name of a person.
- Two new Lead fields record the consent: `Reuse_Consent_At__c` and `Reuse_Consent_Version__c`. The wording and its version (`reuse-v1-2026-12`) are fixed in Apex, not supplied by the caller.
- New permission set `CoinIT_Bank_OnFile`: access to this class, and read-only access to the two consent fields. Not assigned to anyone by this change. Never for the guest user.
- README: demo notes for the action.

## Item rules
Everything is read from the one matched Lead and the files linked to it.

| Item | On file when | Otherwise |
| --- | --- | --- |
| Name and contact | first name, last name, email and mobile are filled | needed |
| Identity check | valid ID number, simulated Home Affairs record found with matching names and not deceased, and an "ID document" file | needed |
| Tax residency | declaration time and residencies are filled | needed |
| Proof of address | newest "Proof of address" file is 90 days old or less | older: out of date; none: needed |
| Tax number permission, source of funds, public official answers, goal, risk level, monthly amount | never | needed |

The last row is deliberate. Those answers are saved on an investment Case, which has no link to an application reference.
Joining a Case to a Lead by email would trust an unproven email. So the customer is asked for them.

## Trust: a guest can create a Lead with any email
- The action reads only the single Lead whose application reference AND email both match. It never searches by email, and never gathers other Leads, Contacts, Cases or drafts.
- The reference is shown only to the person who submitted that application. A Lead planted with someone else's email has its own reference, so it cannot appear in that person's lookup.
- A wrong pair, an unknown reference, a blank input and a converted Lead all give the same `NO_MATCH` answer, and nothing is written.
- The invest page reads no Lead today and this change does not touch it. Any later prefill must ask for the reference and email through this action, never match on email alone.
- "On file" means received from the applicant, not verified by the bank.

## Security and limits
- The class is `without sharing` and reads in system mode, because the agent user does not own these Leads. The identity check inside it is the control.
- Demo-level check only: no rate limit, and the reference is six random digits. Recorded in the demo notes.
- No consent, no query. Consent is recorded only when the pair matches. The Lead keeps the latest consent, not a history.
- Proof of address age is counted from the upload date; the document's own date is not read.

## Not in this change
Agent bundles, chat, the invest page, and re-use of earlier investment answers.

## How you will check it
Nothing changes on the website. Check after the factory deploys.
1. On `/open-account`, apply with a made-up ID number ending 9999. Add an ID document photo and a proof of address photo (any test pictures). You will see an application reference.
2. In Setup, open Developer Console, then Execute Anonymous. Paste the snippet from the README with that reference and email. The log shows `OK`; on file: name and contact, identity check, tax residency, proof of address; the six investment items are needed.
3. Run it again with a different email. The log shows `NO_MATCH` and empty lists.
4. Run it with consent `false`. The log shows `CONSENT_NEEDED` and empty lists.
