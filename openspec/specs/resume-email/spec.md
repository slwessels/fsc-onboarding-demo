# resume-email Specification

## Purpose

TBD - created by archiving change remove-drafts-enable-resume-email. Update Purpose after archive.

## Requirements

### Requirement: Resume email is limited and holds no personal data
When the switch is on, saving an application SHALL queue at most one resume email per Lead per hour. The body SHALL hold the reference and the resume link only.

#### Scenario: Email queued once
- **WHEN** the switch is on and a made-up applicant saves About you twice within an hour
- **THEN** one email is queued, and its body contains no ID number

#### Scenario: Switch off
- **WHEN** the switch is off or missing
- **THEN** no email is queued
