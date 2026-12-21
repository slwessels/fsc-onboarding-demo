# ready-to-invest-view Specification

## Purpose

TBD - created by archiving change ready-to-invest-view. Update Purpose after archive.

## Requirements

### Requirement: Ready to invest list
The system SHALL show approved customers who have no active investment account, longest-waiting first, with name, application reference, approved date, days since approval and last activity.

#### Scenario: Mixed customers
- **WHEN** seven customers are approved with no investment account, one approved customer has an active investment account and one application is not approved
- **THEN** the view lists the seven, oldest approval first, and neither of the other two

#### Scenario: Last activity unknown
- **WHEN** a customer has no recorded app or web activity
- **THEN** the row shows "None held"

### Requirement: Open service issue flag
The system SHALL flag a ready customer who has an open Case, other than an investment request, with the case number, and SHALL NOT flag a customer whose Cases are all closed.

#### Scenario: Open and closed Cases
- **WHEN** one ready customer has an open Case and another has only a closed Case
- **THEN** only the first row shows the flag, and the tile "With open issue" counts one

### Requirement: Safe re-runnable seed
The seed SHALL rebuild only person accounts whose email starts `zzdemo.ready.` and their records, and SHALL NOT change any other record.

#### Scenario: Run twice
- **WHEN** the seed runs twice, with another account and form present
- **THEN** the demo set is the same size after each run and the other records are unchanged
