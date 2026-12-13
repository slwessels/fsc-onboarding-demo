# kyc-officer-screen Specification

## Purpose

TBD - created by archiving change kyc-screen-ci-reference-fix. Update Purpose after archive.

## Requirements

### Requirement: Find an application by CI reference
The system SHALL show the CI reference on the Application Form and as a column of the CoinIT KYC Queue, so the officer can search for it.

#### Scenario: Reference in the queue
- **WHEN** a Lead is submitted and its Application Form is made
- **THEN** the form holds the Lead's CI reference and the queue shows it next to Name, Stage and Created Date

### Requirement: ID check panel renders
The ID check panel SHALL load without an Apex caching error and SHALL show the uploaded ID photo and proof of address next to the captured details and the Home Affairs result, above the Decision form.

#### Scenario: Officer opens the form
- **WHEN** an officer opens an Application Form with uploaded documents
- **THEN** no red error shows and the panel shows photos and details side by side
