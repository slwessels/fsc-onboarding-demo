# officer-decision Specification

## Purpose

TBD - created by archiving change approve-and-refer. Update Purpose after archive.

## Requirements

### Requirement: Approve creates a person account
Approve SHALL create a Person Account for a site applicant, link it to the ApplicationForm and PartyProfile, open the financial account of the chosen type, set the form Stage and Lead status to Approved, record who decided, when and why, and create the banker task to offer an investment product.

#### Scenario: Site applicant approved
- **WHEN** an officer approves a form that has a Lead and no account
- **THEN** a person account (not a business account) exists, linked to the form and profile, with one financial account of the chosen type
- **AND** the form and Lead are Approved, the Lead has decision date, officer and reason, and a banker task exists

#### Scenario: No deposit
- **WHEN** the application has no opening deposit
- **THEN** the new financial account has a zero balance

#### Scenario: Chosen type
- **WHEN** the form's product is Everyday or Savings
- **THEN** the financial account is Checking or Savings to match

#### Scenario: Same email as an existing person account
- **WHEN** a person account with the same email already exists
- **THEN** nothing is created or changed and the officer is told to resolve it

#### Scenario: Existing customer
- **WHEN** the form already has an account (Thandi Mokoena)
- **THEN** that account is used and no new account is created

#### Scenario: Blocked checks
- **WHEN** identity is not Accepted, screening is not Clear, or risk is High
- **THEN** approval is refused and nothing is created

### Requirement: Refer puts the application on hold
Refer SHALL set the form to On Hold, the product line and customer-visible status to Need More Info and the Lead to Under review, log the reason, and create no account.

#### Scenario: Referred
- **WHEN** an officer refers an application with a reason
- **THEN** the form is On Hold, the Lead is Under review, the customer status is Need More Info, the reason is logged, and no account exists

### Requirement: A decision is all or nothing
If any step of a decision fails, no record from that decision SHALL remain.

#### Scenario: Failure
- **WHEN** a step fails part way
- **THEN** all changes are rolled back and the officer sees an error
