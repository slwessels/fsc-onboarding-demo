# draft-removal Specification

## Purpose

TBD - created by archiving change remove-drafts-enable-resume-email. Update Purpose after archive.

## Requirements

### Requirement: No draft code or object remains
The repository SHALL contain no `Application_Draft__c` object, draft controller, draft permission set or script that assigns it.

#### Scenario: Search finds no draft code
- **WHEN** the repository is searched for `Application_Draft__c` and `CoinitDraftController`
- **THEN** only the destructive change files and archived history match
