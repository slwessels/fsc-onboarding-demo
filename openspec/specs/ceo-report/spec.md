# ceo-report Specification

## Purpose

TBD - created by archiving change ceo-monday-report. Update Purpose after archive.

## Requirements

### Requirement: Channel on the application
The open account page SHALL send the `channel` link parameter, and the Lead SHALL store it only when it is one of Email, SMS, App, Web, Influencer or Agent network, otherwise Web.

#### Scenario: Known channel
- **WHEN** an application starts from a link with `?channel=email`
- **THEN** the Lead has Source Channel Email

#### Scenario: Unknown or missing channel
- **WHEN** the parameter is missing or not in the list
- **THEN** the Lead has Source Channel Web and no error is shown

### Requirement: Seed data is separate and repeatable
Seed Leads SHALL have email prefix `zzseed.` and `Is_Seed__c` true, and the seed run SHALL delete and rebuild only those rows.

#### Scenario: Computed figures
- **WHEN** the seed has run
- **THEN** investment holders divided by customers is between 13.5 and 14.5 percent, and average days to approval is below 9 and falls over the weeks

### Requirement: Simulated labels
Every dashboard tile and report title SHALL say simulated demo data and name its source.

#### Scenario: Seed filter off
- **WHEN** the seed filter is switched off
- **THEN** only real applications remain in the application reports

### Requirement: Guest access unchanged
The guest permission set SHALL NOT gain access to any new object or field.

#### Scenario: Guest check
- **WHEN** the guest permission set is read
- **THEN** it has no permission on Campaign_Result__c, Seed_Customer_Base__c or the new Lead fields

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
