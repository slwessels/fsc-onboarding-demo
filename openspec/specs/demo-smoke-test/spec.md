# demo-smoke-test Specification

## Purpose

A repeatable check that the live site works before a demo, with made-up data that is removed afterwards.

## Requirements

### Requirement: Repeatable live smoke test
The repository SHALL have a script that runs the application journey on the live site as a guest with made-up data and reports pass or fail for each run.

#### Scenario: Happy run
- **WHEN** a guest completes screens 1 to 4, reviews and submits
- **THEN** a reference is shown, and the application is Submitted with one Application Form and a matching address

#### Scenario: Resume run
- **WHEN** a guest leaves after screen 1 and opens the resume link in a fresh browser
- **THEN** screen 2 opens with the same reference

#### Scenario: Mismatch run
- **WHEN** the proof of address file is named mismatch.jpg
- **THEN** the back-office check reports a mismatch

#### Scenario: Clean up
- **WHEN** a run ends, passed or failed
- **THEN** the Leads and Application Forms with that run's zzdemo. email are deleted
