# test-stability Specification

## Purpose

TBD - created by archiving change fix-time-of-day-test-and-refresh-report. Update Purpose after archive.

## Requirements

### Requirement: Date tests do not depend on the time of day
Apex tests that compare a stored date with "today" SHALL read today as the same user, in the same time zone, as the code that stored it.

#### Scenario: Users a day apart
- **WHEN** two users 26 hours apart in time zone each start an application
- **THEN** each Lead's start date equals that user's own day, at any hour the test runs
