# pdf-documents Specification

## Purpose

TBD - created by archiving change 2026-12-12-duplicate-flag-and-pdf-proof. Update Purpose after archive.

## Requirements

### Requirement: PDF documents
The system SHALL accept PDF, JPG and PNG for the ID document and proof of address up to 1.5 MB, and SHALL refuse other types and larger files.

#### Scenario: PDF proof
- **WHEN** a customer adds a PDF proof of address
- **THEN** it is saved, the page shows a file icon and name, and the officer can open it

#### Scenario: Mismatch PDF
- **WHEN** the PDF name contains "mismatch"
- **THEN** the simulated read differs from the typed address

#### Scenario: Other types
- **WHEN** a text file or a file over 1.5 MB (PDF) is added
- **THEN** it is refused
