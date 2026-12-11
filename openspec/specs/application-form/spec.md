# application-form Specification

## Purpose

TBD - created by archiving change application-form-on-submit. Update Purpose after archive.

## Requirements

### Requirement: One Application Form per submitted application
When a Lead's `Application_Status__c` becomes Submitted, the system SHALL create exactly one ApplicationForm for it with a product line, a party profile and sample identity, screening and risk records, and SHALL never create a second form for the same Lead.

#### Scenario: Guest submits
- **WHEN** a guest submits an application
- **THEN** one ApplicationForm exists for the Lead with Stage Submitted and UsageType DepositOrigination

#### Scenario: Saved again
- **WHEN** the same Lead is saved again
- **THEN** no second form is created

#### Scenario: In progress
- **WHEN** a Lead is In progress
- **THEN** no form is created

### Requirement: A failed form does not fail the submission
If the form cannot be created, the submission SHALL still succeed and the failure SHALL be recorded on the Lead.

#### Scenario: Creation fails
- **WHEN** the form cannot be saved
- **THEN** the Lead is Submitted and `Application_Form_Error__c` holds a short message
