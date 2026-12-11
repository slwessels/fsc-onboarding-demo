## Why
The public site has not been checked at phone and tablet widths. Overflow, small tap targets, weak contrast and missing labels hurt customers on phones.

## What Changes
- Audit the live home, open-account (every screen) and invest login gate in headless Chrome at 390, 768 and 1440 px wide.
- Fix real layout, contrast, tap-target (44px), label, focus-order and alt-text bugs in the LWC and CSS only. The look stays.
- Add `scripts/smoke/layout-audit.mjs` (read-only, no records written) and a text report `docs/test-report-mobile.md` listing each issue, fixed or not.
- To check the fix, this job's task allows deploying only the changed LWC components to the demo org and publishing the site (the factory still deploys `dev` after merge). No Apex, permissions, `sites/` or `networks/`.

## Capabilities
### New Capabilities
- `mobile-layout`: the public pages stay usable at 390, 768 and 1440 px.

## Impact
LWC html/css/js of the public components, one new script, one report. No Apex, no permissions, no new data.

## How you will check it
1. Open the home page on a phone (or a 390px browser window). Nothing scrolls sideways and every button is fully visible.
2. Open Open account and go through each screen. Buttons and fields are easy to tap and text on dark areas is readable.
3. Open Invest while signed out. The login prompt fits the screen.
4. Press Tab through any screen. Focus moves in reading order and is visible.
5. Read `docs/test-report-mobile.md`. Each issue says fixed or not fixed.
