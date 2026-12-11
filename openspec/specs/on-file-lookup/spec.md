# on-file-lookup Specification

## Purpose

Tells an agent which items the bank already has for one application, by name and state only, so a customer who agreed to re-use is not asked for them again.

## Requirements

### Requirement: Names and states only
The lookup SHALL return, for one application, only item names grouped as on file, out of date or needed, and a status. It SHALL NOT return any value, identifier or date.

#### Scenario: Matching application
- **WHEN** the reference and email match an application and consent is given
- **THEN** the status is OK and each of the ten items appears in exactly one list

### Requirement: Identity check
The lookup SHALL answer from a Lead only when its application reference and email both match, and SHALL NOT use any other record matched by email.

#### Scenario: Wrong pair
- **WHEN** the email does not belong to the reference
- **THEN** the answer is NO_MATCH, identical to an unknown reference, and nothing is written

#### Scenario: Planted record
- **WHEN** another Lead carries the same email
- **THEN** its data does not affect the answer for this reference

#### Scenario: Not finished, or refused
- **WHEN** the matching application is In progress or Declined
- **THEN** the answer is NO_MATCH and nothing is written

#### Scenario: Converted Lead
- **WHEN** the matching Lead has been converted
- **THEN** the answer is NO_MATCH

### Requirement: Consent to re-use
The lookup SHALL NOT read any application without consent, and SHALL record the consent time and wording version on a matched Lead.

#### Scenario: No consent
- **WHEN** consent is false or missing
- **THEN** the status is CONSENT_NEEDED, the lists are empty and nothing is written

### Requirement: Proof of address age
Proof of address SHALL be out of date when a proof photo exists and its document date, or upload date if there is none, is more than 90 days old.

#### Scenario: Old proof
- **WHEN** the document date is 91 days old
- **THEN** it is listed as out of date

#### Scenario: Boundary
- **WHEN** the document date is 90 days old
- **THEN** it is listed as on file

### Requirement: Investment answers are not re-used
The lookup SHALL list tax number permission, source of funds, public official answers, goal, risk level and monthly amount as needed.

#### Scenario: Investment items
- **WHEN** an application matches
- **THEN** those six items are listed as needed
