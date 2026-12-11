# application-review Specification

## Purpose

The customer checks and edits their answers on one screen, then declares and submits.

## Requirements

### Requirement: Review before submitting
The system SHALL show personal, address, South African tax and foreign tax answers and document statuses on one screen before Submit, with the ID number and tax numbers masked.

#### Scenario: Review
- **WHEN** the customer finishes foreign tax
- **THEN** the review shows each section with an Edit link and only masked ID and tax numbers

#### Scenario: Missing document
- **WHEN** a document is not saved
- **THEN** the review says it is missing and Submit does not send

### Requirement: Edit and return
Each section SHALL open its screen from Edit and return to the review after saving.

#### Scenario: Change the address
- **WHEN** the customer edits the address and saves
- **THEN** the review shows the new address and the saved step stays at the review

### Requirement: Foreign tax answers are saved before review
The system SHALL save foreign tax answers on the same Lead, only for a caller with the reference and resume code, and keeping only masked tax numbers.

#### Scenario: Resume at the review
- **WHEN** a customer reopens an application whose foreign tax answers are saved
- **THEN** the review shows them

### Requirement: Submit keeps one application
Submit SHALL set the same Lead to Submitted, show its reference and create no other Lead.

#### Scenario: Submit
- **WHEN** a guest submits from the review
- **THEN** exactly one Lead holds the reference, with status Submitted
