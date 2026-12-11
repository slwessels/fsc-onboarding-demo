## ADDED Requirements

### Requirement: Residential address is saved on the application
The system SHALL save street, suburb, city, province and postal code on the same Lead at screen 2, and SHALL NOT submit an application without them.

#### Scenario: Save the address
- **WHEN** a guest with the right resume code saves a complete address
- **THEN** the same Lead holds it and the next screen is South African tax

#### Scenario: Incomplete address
- **WHEN** a field is missing, the province is unknown or the postal code is not 4 digits
- **THEN** nothing is saved

### Requirement: Location lookup is simulated and keeps no coordinates
The system SHALL ask in its own words before the browser location prompt, SHALL NOT read, store or send coordinates, and SHALL return a made-up address labelled simulated that the customer can edit.

#### Scenario: Location allowed
- **WHEN** the customer agrees and the browser allows location
- **THEN** a simulated address fills the editable fields and asks "Is this where you live?"

#### Scenario: Location denied or unavailable
- **WHEN** the browser denies or cannot give a location
- **THEN** the customer can type the address and continue
