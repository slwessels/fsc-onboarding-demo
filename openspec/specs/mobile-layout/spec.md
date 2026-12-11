# mobile-layout Specification

## Purpose

TBD - created by archiving change mobileLayoutAudit. Update Purpose after archive.

## Requirements

### Requirement: Usable at phone, tablet and desktop widths
The public pages SHALL fit 390, 768 and 1440 px wide without sideways scroll, clipped buttons, controls under 44px, unlabelled fields or images without alt text.

#### Scenario: Phone width
- **WHEN** a page is opened at 390px wide
- **THEN** its content fits the width and every control is at least 44px tall

#### Scenario: Dark sections
- **WHEN** text sits on a dark section
- **THEN** its contrast is at least 4.5 to 1
