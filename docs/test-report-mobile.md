# Mobile and layout report

Run 2026-12-11 on the live site (https://test9.my.site.com/coinit) with `node scripts/smoke/layout-audit.mjs`: headless Chrome as a guest at 390, 768 and 1440 px wide. Pages: home, open account (before we start, screens 1 to 5, application received, the "not a resident" waiting-list form) and the invest login gate. Made-up data only; the three test applications were deleted at the end.

Checks (script, not by eye): sideways scroll and anything past the right edge, controls under 44px, controls with no accessible name, images and SVGs with no alt or aria-hidden, text contrast against its background (4.5 to 1, 3 to 1 for large text; the worst gradient stop is used), Tab order (focus jumping up the page) and a visible focus ring. Heuristics, so [LOW] confidence on contrast and focus: a person should still look at the page.

Before: 539 findings (one per control per screen per width, so one cause repeats many times). After the fixes below: 57. All 57 are in parts this repo does not own: 45 are the theme's "Skip to Main" link (item 8) and 12 are the platform login form on the invest page (item 7).

How the "after" number was obtained: this job's task allowed deploying only the changed components (`coinitUi`, `coinitNav`, `coinitFooter`, `coinitHome`, `coinitOpenAccount`) to the demo org with `sf project deploy start -d <component>` and publishing the site, then re-running the audit on the live site. Nothing else was deployed. The supervisor still deploys `dev` after merge.

## Found and fixed (LWC and CSS only)

| # | Issue | Where | Widths | Fix |
|---|---|---|---|---|
| 1 | Yes/No radio rows 24px tall (Before we start, WhatsApp, US person, other country, proof type) | open-account screens 0 to 4 | all | Rows are at least 44px tall (`coinitUi.css`) |
| 2 | "Start again", "Edit" (x4 on review) and "I do not have a tax number" link-buttons 18 to 36px tall | open-account | all | 44px minimum size (`coinitOpenAccount.css`) |
| 3 | Footer links ("Open an account", "Invest", "Log in") 24px tall | every page | all | 44px rows (`coinitFooter.css`) |
| 4 | Header links Banking and Invest 42px, "Log in" 24px, "Open account" button 42px, brand link 34px (header and footer) | every page | 1440 (brand: all) | 44px minimum (`coinitNav.css`, `coinitFooter.css`) |
| 5 | Savings estimator slider 36px tall | home | all | 44px (`coinitHome.css`) |
| 6 | Two decorative SVGs (tick, investment line) with no aria-hidden, so a screen reader meets an unnamed graphic | home | all | `aria-hidden="true"` (`coinitHome.html`) |

## Checked and fine

- No sideways scroll and nothing clipped or past the screen edge at any width, on any screen.
- Every input, select and button has an accessible name.
- Tab order follows reading order on every screen and every control shows a focus ring (outline from `coinitUi.css`).
- No images without alt text.
- Contrast: no failures on the dark sections (hero, strip, estimator, call to action, header, footer). The bank-card text on the mint gradient was flagged at first; that was the script mis-reading a see-through gradient layer, and the script now ignores such layers. Ratio on the real mint colours is well above 4.5 to 1 [LOW: judged from the colour values, not by eye].
- 768px uses the phone menu (burger button under 860px): fine.

## Not fixed

| # | Issue | Why |
|---|---|---|
| 7 | Invest login gate: "Log In" button 34px, username and password fields 32px, "Forgot your password?" link 24px | These are the platform's standard login form, outside our components and out of reach of our CSS. Fixing them needs the site theme or branding (`sites/`, `networks/`), which this job may not touch. Left for the owner. |
| 8 | "Skip to Main" link 24x12px (36px tall on open-account) | Added by the site theme. Same reason. It is hidden until it has keyboard focus. |

## Not checked

- Real phone hardware, the real camera and the phone's own location prompt (the audit fakes the position).
- Signed-in screens and the back-office pages.
- Other browsers than Chrome.
- Screen reader behaviour (only labels and aria attributes were read).
- Colour contrast over pictures (none found on these pages).
