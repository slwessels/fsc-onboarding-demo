## ADDED Requirements

### Requirement: ID capture and personal details under the ID check panel
The KYC application page SHALL show, under the ID check panel, an ID capture card (ID document file link, masked ID number, date of birth, gender, citizenship) and a Personal details card (name, email, mobile, WhatsApp, home address, account type, tax residency). ID and tax numbers SHALL be masked. These fields SHALL NOT affect the verdict or the approve gate.

#### Scenario: Officer opens a submitted application
- **WHEN** an officer opens an Application Form that has a Lead
- **THEN** both cards show what the customer gave, and a missing value reads "Not given"

#### Scenario: ID number cannot be read
- **WHEN** the ID number does not parse
- **THEN** date of birth, gender and citizenship say they cannot be read, and approval stays blocked as before

### Requirement: One Application Form page in every app
On desktop, an Application Form SHALL open on `CoinIT_KYC_Application` in every app that has no page of its own, and in both CoinIT apps.

#### Scenario: Officer opens a form from CoinIT Back Office
- **WHEN** an officer opens an Application Form in CoinIT Back Office
- **THEN** the page shows the ID check panel, the two cards, the decision flow, the record details and the related lists
