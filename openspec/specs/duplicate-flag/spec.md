# duplicate-flag Specification

## Purpose

TBD - created by archiving change 2026-12-12-duplicate-flag-and-pdf-proof. Update Purpose after archive.

## Requirements

### Requirement: Flag a repeated email
The system SHALL flag an application whose email matches, ignoring case, another application, and SHALL NOT block, merge or tell the customer.

#### Scenario: Same email in other case
- **WHEN** a second application is saved with the same email in different case
- **THEN** it is saved normally, `Possible_Duplicate__c` is true and `Duplicate_Of__c` holds the other reference

#### Scenario: Officer sees it
- **WHEN** an officer opens a flagged application
- **THEN** the review page and the ID check panel show "Possible duplicate of" with the other reference

#### Scenario: Guest access unchanged
- **WHEN** the check runs for a guest
- **THEN** it runs in Apex only and returns nothing about other records to the page
