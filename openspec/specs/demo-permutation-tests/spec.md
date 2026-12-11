# demo-permutation-tests Specification

## Purpose

TBD - created by archiving change permutation-test-suite. Update Purpose after archive.

## Requirements

### Requirement: Permutation run
The system SHALL provide a script that submits at least 12 different made-up applications on the live guest site and checks each outcome in the browser and in the org.

#### Scenario: Run
- **WHEN** the script runs
- **THEN** it prints one PASS or FAIL per permutation and exits non-zero on any FAIL

### Requirement: Clean and masked
The script SHALL delete every record it made and SHALL never print a full ID number, resume code or org link.

#### Scenario: Clean up
- **WHEN** the run ends, even after a failure
- **THEN** no record with the email prefix zzdemo. is left

### Requirement: Written report
The script SHALL write docs/test-report.md with expected, actual and pass or fail for each permutation, and the bugs found.

#### Scenario: Report
- **WHEN** a run finishes
- **THEN** the report lists every permutation and masks every ID number
