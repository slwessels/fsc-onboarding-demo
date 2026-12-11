# application-intake Specification

## Purpose

TBD - created by archiving change save-at-screen-one. Update Purpose after archive.

## Requirements

### Requirement: Application saved after screen 1
The system SHALL create one Lead with status In progress when screen 1 is completed, show its reference, and update that Lead on later screens.

#### Scenario: Screen 1 then submit
- **WHEN** a guest completes screen 1 and later submits
- **THEN** exactly one Lead exists for the application and its status is Submitted

### Requirement: Resume needs the secret code
The system SHALL change or return an unfinished application only to a caller with its reference and resume code, or to the signed-in customer who created it. The code SHALL be stored only as a hash.

#### Scenario: Wrong code
- **WHEN** a guest gives a reference with a wrong code
- **THEN** nothing is returned or changed

### Requirement: Resume email is off by default
The system SHALL NOT send email unless an administrator turns the switch on.

#### Scenario: No switch record
- **WHEN** an application is started
- **THEN** no email is sent

### Requirement: Unfinished applications expire
A scheduled job SHALL delete In progress applications not saved for 30 days and SHALL keep all others.

#### Scenario: Old and unfinished
- **WHEN** the job runs and an In progress application was last saved 31 days ago
- **THEN** it is deleted
