## ADDED Requirements

### Requirement: One window for last week
Every dashboard tile that shows approved accounts for the last 7 days or last week SHALL count the same rows: approvals decided from 7 days ago to yesterday.

#### Scenario: Gauge equals headline
- **WHEN** the seed has run
- **THEN** the 7-day approved gauge, the headline Approved tile and the latest weekly approvals bar show the same number

### Requirement: Readable headline strip
Each headline tile SHALL have a title of 10 characters or fewer, and the change row SHALL say it is against last week.

#### Scenario: Narrow screen
- **WHEN** the dashboard is shown 390 px wide
- **THEN** no tile title ends in an ellipsis

### Requirement: Realistic risk gauges
After the seed, the KYC pass rate SHALL be 93 to 96 percent and the manual review share 8 to 12 percent, with In progress rows left out.

#### Scenario: Seed figures
- **WHEN** the seed has run
- **THEN** the two averages fall inside those ranges and week 9 shows more ID mismatch referrals than any other week
