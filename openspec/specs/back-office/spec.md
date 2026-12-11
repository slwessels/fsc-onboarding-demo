# back-office Specification

## Purpose

TBD - created by archiving change back-office-application. Update Purpose after archive.

## Requirements

### Requirement: One Application Form per submitted application
Submitting an application SHALL create exactly one Application Form linked to the Lead, and the Lead SHALL read Submitted.

#### Scenario: Submit
- **WHEN** an applicant submits
- **THEN** one Application Form has that LeadId, and the Lead Status and Application Status are Submitted

#### Scenario: Submit again
- **WHEN** the same application is submitted a second time
- **THEN** no further Application Form is created

### Requirement: Address check in the back office
The back-office panel SHALL show the typed address next to the simulated read of the proof of address, marked match or mismatch, with the proof and ID photos side by side, on the Lead and Application Form pages.

#### Scenario: Different address
- **WHEN** the simulated read differs from the typed address
- **THEN** the panel shows a mismatch badge and the verdict asks for a check
