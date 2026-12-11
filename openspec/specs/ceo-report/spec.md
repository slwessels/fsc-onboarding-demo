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
