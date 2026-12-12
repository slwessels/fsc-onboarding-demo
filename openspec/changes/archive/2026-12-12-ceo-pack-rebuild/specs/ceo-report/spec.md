## ADDED Requirements

### Requirement: Every dashboard tile has a grouped source
Every CEO Monday component that plots values SHALL read a Summary or Matrix report with at least one grouping, and `scripts/validate.sh` SHALL fail when one does not.

#### Scenario: Tabular source
- **WHEN** a dashboard component points at a tabular report
- **THEN** `scripts/validate.sh` fails and names the component

### Requirement: Twelve weeks of simulated history
The seed SHALL create 12 weeks across six channels with one star channel, one underperforming channel and one bad week with a stated cause, and SHALL keep investment-ready at 14.0 percent.

#### Scenario: Rerun and remove
- **WHEN** the seed runs twice, then the remove script runs
- **THEN** row counts are the same after both runs, and only seed rows are gone after removal

### Requirement: Labelled as simulated
Every tile and report title SHALL say simulated demo data and name its source, and real applications SHALL still appear beside the seed rows.

#### Scenario: A real application appears
- **WHEN** a real test application is submitted
- **THEN** it shows in the open-applications list beside the seed rows
