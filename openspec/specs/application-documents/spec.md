# application-documents Specification

## Purpose

TBD - created by archiving change documents-per-screen. Update Purpose after archive.

## Requirements

### Requirement: Guest document upload
The system SHALL let a guest attach a JPG or PNG photo to their own unfinished application using its reference and resume code.

#### Scenario: Guest uploads
- **WHEN** a guest uploads a photo with the right reference and code
- **THEN** one file of that type is attached to the application

#### Scenario: Wrong code, type or size
- **WHEN** the code is wrong, the file is not a JPG or PNG, or it is too large
- **THEN** nothing is saved and a plain message is shown

#### Scenario: Re-take
- **WHEN** a document of the same type is uploaded again
- **THEN** it replaces the earlier one

### Requirement: Proof of address
The system SHALL accept a bill, bank statement or lease dated within 3 months and run a simulated address check that never calls out.

#### Scenario: Too old or future date
- **WHEN** the date is more than 3 months old or in the future
- **THEN** the upload is refused

#### Scenario: Simulated read
- **WHEN** a proof of address is accepted
- **THEN** a made-up address read from it is stored and shown labelled as simulated
