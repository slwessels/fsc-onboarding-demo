# application-hardening Specification

## Purpose

TBD - created by archiving change harden-apply-form. Update Purpose after archive.

## Requirements

### Requirement: Submit needs both photos on the server
The system SHALL refuse Submit with a plain message when the Lead has no ID document photo or no proof of address photo.

#### Scenario: Missing photo
- **WHEN** a caller with the reference and code submits without a proof of address
- **THEN** the call is refused and the Lead stays In progress

### Requirement: Saving locks the screen
The page SHALL disable Back, Next and the fields while a screen saves or a photo is shrunk or uploaded, and Next SHALL wait for a re-take to finish.

#### Scenario: Upload fails
- **WHEN** the upload of a new photo fails
- **THEN** the page says so and does not show the photo as saved

### Requirement: Location lookup is bounded and polite
The lookup SHALL stop after 10 seconds, keep the fields editable, ask before replacing typed text, and clear only what it filled.

#### Scenario: Prompt ignored
- **WHEN** the customer ignores the browser prompt
- **THEN** after 10 seconds the page says the location could not be used

### Requirement: No placeholder address read
The system SHALL NOT store a placeholder as the read of a proof of address, and SHALL fill the read from the saved address when it is missing.

#### Scenario: Proof before address
- **WHEN** the proof is added before the address and the address is then saved
- **THEN** the address check is a match

### Requirement: Start is idempotent
Start with a key already used SHALL return the same reference and create no second Lead.

#### Scenario: Lost reply
- **WHEN** start is sent twice with one key
- **THEN** one Lead exists

### Requirement: Resume is limited and falls back
After 5 wrong codes for one application resume SHALL pause for 15 minutes, counted on the Lead. A bad link SHALL fall back to the application stored in the browser with a plain message.

#### Scenario: Wrong codes
- **WHEN** 5 wrong codes are tried
- **THEN** the sixth try is refused even with the right code, until 15 minutes pass
