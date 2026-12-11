## ADDED Requirements

### Requirement: Any 13-digit ID number is accepted
The system SHALL accept as an ID number any value that is exactly 13 digits after spaces are removed, on the apply page and on every Apex save and submit. It SHALL NOT refuse an ID number for its date, check digit or citizenship digit.

#### Scenario: Fails the stricter check
- **WHEN** a customer gives 13 digits with an impossible date or a wrong check digit
- **THEN** the application saves and submits, and the simulated Home Affairs check finds no record

#### Scenario: Not 13 digits
- **WHEN** a customer gives a value that is not 13 digits
- **THEN** a short message asks for 13 digits and nothing is saved
