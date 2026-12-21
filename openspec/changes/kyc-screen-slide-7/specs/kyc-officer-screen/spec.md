## ADDED Requirements

### Requirement: KYC screen matches slide 7
The Application Form header SHALL show the form number, Lead, Stage and Submission Date. The ID check panel SHALL show the title block (name, CI reference, masked ID, verdict badge), the ID photo and proof of address with file links, the given-vs-Home-Affairs table with a tick where the two sides match, and the address check, and nothing else besides the duplicate banner.

#### Scenario: Officer opens a matching application
- **WHEN** an officer opens a submitted Application Form whose details and address match
- **THEN** the badge reads "Details match the Home Affairs record" and every detail row and address row shows a tick

### Requirement: Address check per field
The address check SHALL show one row each for Street, Suburb, City, Province and Postal code, typed next to the simulated read, with a mark per row. The overall Match or Mismatch, the verdict and the approve gate SHALL keep using the whole address.

#### Scenario: One field differs
- **WHEN** the read differs from the typed address only in the city
- **THEN** only the City row is marked as different and the overall result is Mismatch
