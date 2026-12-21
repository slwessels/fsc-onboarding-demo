# application-intake Specification

## Purpose

TBD - created by archiving change save-at-screen-one. Update Purpose after archive.

## Requirements

### Requirement: Application saved after screen 1
The system SHALL create one Lead with status In progress when screen 1 is completed, show its reference, and update that Lead on later screens.

#### Scenario: Screen 1 then submit
- **WHEN** a guest completes screen 1 and later submits
- **THEN** exactly one Lead exists for the application and its status is Submitted

### Requirement: Resume needs the secret code
The system SHALL change or return an unfinished application only to a caller with its reference and resume code, or to the signed-in customer who created it. The code SHALL be stored only as a hash.

#### Scenario: Wrong code
- **WHEN** a guest gives a reference with a wrong code
- **THEN** nothing is returned or changed

### Requirement: Resume email is off by default
The system SHALL NOT send email unless an administrator turns the switch on.

#### Scenario: No switch record
- **WHEN** an application is started
- **THEN** no email is sent

### Requirement: Unfinished applications expire
A scheduled job SHALL delete In progress applications not saved for 30 days and SHALL keep all others.

#### Scenario: Old and unfinished
- **WHEN** the job runs and an In progress application was last saved 31 days ago
- **THEN** it is deleted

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

### Requirement: Any 13-digit ID number is accepted
The system SHALL accept as an ID number any value that is exactly 13 digits after spaces are removed, on the apply page and on every Apex save and submit. It SHALL NOT refuse an ID number for its date, check digit or citizenship digit.

#### Scenario: Impossible date
- **WHEN** a customer gives 13 digits with an impossible date
- **THEN** the application saves and submits, and the simulated Home Affairs check finds a record with the nearest real date, marked "(simulated correction)" on both sides

#### Scenario: Wrong check digit or unknown citizenship digit
- **WHEN** a customer gives 13 digits with a real date, and the check digit is wrong or the citizenship digit is not 0 or 1
- **THEN** the application saves and submits, and the simulated Home Affairs check finds a record; an unknown citizenship digit reads "Not stated" on both sides

#### Scenario: Not 13 digits
- **WHEN** a customer gives a value that is not 13 digits
- **THEN** a short message asks for 13 digits and nothing is saved
