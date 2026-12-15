## ADDED Requirements

### Requirement: Queue rows carry a reference
Every queued Application Form SHALL have an Application Reference, and a backfill SHALL fill missing ones without clashes and without changing any other field.

#### Scenario: Backfill
- **WHEN** the backfill runs
- **THEN** each queued form without a reference gets a unique CI- reference and no other field changes

#### Scenario: Dry run
- **WHEN** the backfill runs in dry-run mode
- **THEN** it reports the count and changes nothing

#### Scenario: Re-run and protected forms
- **WHEN** the backfill runs again, or meets AF-00000965 or AF-00000966
- **THEN** forms that already have a reference, and those two forms, are not changed
