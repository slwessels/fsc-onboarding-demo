# demo-reset Specification

## Purpose

TBD - created by archiving change reset-script-and-end-to-end. Update Purpose after archive.

## Requirements

### Requirement: Reset removes only demo test applications
The reset script SHALL delete only records created for Leads whose email starts `zzdemo.`, and SHALL NOT delete or change any record whose email starts `zzseed.`.

#### Scenario: Demo application removed
- **WHEN** the script runs after a test application was approved
- **THEN** the Lead, form, profile, person account, financial account and tasks of that application are gone

#### Scenario: Seeded report data kept
- **WHEN** a Lead with email starting `zzseed.` exists
- **THEN** it and its related records are unchanged after the script runs

### Requirement: Thandi Mokoena can be decided again
The reset script SHALL restore the demo customer so that she can be approved and referred.

#### Scenario: After a decision
- **WHEN** Thandi was approved or referred and the script runs
- **THEN** her form is Submitted, her product line is Submitted, and decision tasks and financial accounts made by the decision are gone

### Requirement: Agent answers for a site applicant
The status flow SHALL verify on email and date of birth and answer for an applicant who has no account yet.

#### Scenario: Site applicant
- **WHEN** the email and date of birth (from the ID number) match a party profile with a Lead and no account
- **THEN** the answer gives the application's status

#### Scenario: Wrong date of birth
- **WHEN** the date of birth does not match
- **THEN** no application information is shared
