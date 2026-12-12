## ADDED Requirements

### Requirement: Headline strip renders
The headline strip SHALL be five Metric tiles with the latest week value and five change tiles with the signed change against last week, and SHALL NOT use a Table component.

#### Scenario: Strip after refresh
- **WHEN** the dashboard is refreshed after the seed
- **THEN** all ten tiles show a number and none shows an error

### Requirement: Risk gauges are real percentages
The manual review and KYC pass gauges SHALL show a percentage from 0 to 100 on a 0 to 100 scale with green, amber and red bands.

#### Scenario: Seeded rows
- **WHEN** the seed has run
- **THEN** each gauge value is between 0 and 100

### Requirement: Scripted refresh
The repo SHALL provide `scripts/refresh-ceo-dashboard.sh`, which finds the dashboard by DeveloperName and refreshes it through the API.

#### Scenario: Refresh
- **WHEN** the script runs against the demo org
- **THEN** the dashboard stops showing No data
