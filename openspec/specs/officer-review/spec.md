# officer-review Specification

## Purpose

TBD - created by archiving change officer-review-page. Update Purpose after archive.

## Requirements

### Requirement: One review screen
The officer page SHALL show applicant details, both uploaded documents, the Home Affairs comparison, screening, risk and Approve / Refer together.

#### Scenario: Both documents open
- **WHEN** an officer opens an application with an ID document and a proof of address
- **THEN** the page shows both, and each opens in full

### Requirement: Mismatch blocks approval
The identity result SHALL follow the ID check panel verdict, and a mismatch SHALL block approval in the flow and Apex, not only in the page.

#### Scenario: Mismatch
- **WHEN** the panel verdict is not a match and the officer chooses Approve
- **THEN** the identity result is Rejected and approval is refused

#### Scenario: Match
- **WHEN** the panel verdict is a match
- **THEN** the identity result is Accepted and approval is allowed

#### Scenario: No Lead
- **WHEN** a form has no Lead (existing demo customer)
- **THEN** the result is not changed and approval is allowed

### Requirement: Queue shows site applications
The queue SHALL list open forms that have a Lead and no account yet.

#### Scenario: Lead only form
- **WHEN** a form has a Lead and no account
- **THEN** it appears in the KYC queue
