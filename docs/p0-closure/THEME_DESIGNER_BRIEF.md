# Brief for the Senior UI/UX Designer: Spenticals light theme + theme toggle

From: CTO. Date: 2026-10-13. Read first: `docs/p0-closure/THEME_DESIGN_DECISIONS.md` (architecture, contrast rules, persistence), `UIUX_REVIEW_TRACKER.md`, the original references in `resources/` (they say "BudgetPro": read as Spenticals), `frontend/lib/core/theme/app_colors.dart`, and the screens in `frontend/lib/features/*/presentation/pages/`.

## Goal
Design a light theme that is the exact counterpart of the existing dark theme (same layout, spacing, radii, typography, components), plus the control that switches Light / Dark / System. The dark theme is shipped and must not change.

## Pages to show in LIGHT (and the dark reference beside each)
| Design ID | Page / component | Notes |
|-----------|------------------|-------|
| UX-THEME-1 | Token table and palette sheet | Roles (see below), hex for dark AND light, computed contrast ratios, derived-shade labels |
| UX-THEME-2 | Theme toggle control | "Appearance" row in Profile > Settings + bottom sheet (System default / Light / Dark) in all three selected states; focus, pressed, disabled-free; what it looks like while the theme animates |
| UX-THEME-3 | Splash + onboarding (all onboarding steps) | Logo in light, step indicator |
| UX-THEME-4 | Register / Login | Default, focused field, error state, loading button, offline banner + Retry |
| UX-THEME-5 | OTP page | Boxes empty/filled/error; resend button with 30 s countdown and enabled state |
| UX-THEME-6 | Forgot password + Reset password | Including success state |
| UX-THEME-7 | Home | Cards, greeting, amounts, pills, bottom nav with the `+` button |
| UX-THEME-8 | Transactions list | Empty state and populated state, income vs expense colouring |
| UX-THEME-9 | Add expense | Form, validation error, category chips |
| UX-THEME-10 | Budget plan | Progress bars, over-budget state |
| UX-THEME-11 | Profile | Settings tiles incl. Appearance row |
| UX-THEME-12 | Edit-profile dialog | Fields, error, buttons |
| UX-THEME-13 | One master page (e.g. Categories) | Shows the master list/card pattern used by the other master pages |

Show every page at phone width (390 px) and ONE wide-screen (1200 px) frame for Home to show the max-width container in both themes. Show the web `theme-color`/browser background as a note.

## Roles to define (names fixed, values yours)
`background`, `backgroundGradientStart`, `backgroundGradientEnd`, `surface`, `surfaceHigh`, `card`, `cardHigh`, `field`, `border`, `borderStrong`, `textPrimary`, `textSecondary`, `textTertiary`, `onBrand`, `brand`, `brandDeep`, `accent`, `accentText`, `amber`, `amberText`, `success`, `successText`, `danger`, `dangerText`, `scrim`, `shadow`. Add a role only if a page truly needs it and tell the CTO why. The dark column MUST equal today's values (`app_colors.dart`): midnight #0F0A1E background, surface #1A1030, surfaceHigh #251840, text white / 70% / 45%, border 12% white, field 10% white, card 8% white, cardHigh 13% white, danger #EF4444, success #10B981.

## Constraints
- Brand hex values are FIXED: #6C2EFA, #0F0A1E, #F59E0B, #A78BFA. Do not change them. Use darker "derived" shades only for text/icons that would fail contrast in light (lavender #A78BFA is about 2.7:1 and amber #F59E0B about 2.1:1 on white). Label every derived colour "derived". If you conclude a brand hex must change for the light theme, do NOT change it: mark `OWNER DECISION PENDING (default: keep brand hex, add derived shades)` and explain.
- Product name Spenticals only. INR with the rupee sign and Indian grouping (₹1,23,456).
- WCAG 2.2 AA: text 4.5:1 (large 3:1); borders of inputs/meaningful icons/graphics 3:1; visible focus ring 3:1; state never conveyed by colour alone. Alpha colours must be composited over their real background before computing ratios. State the formula and the exact background for every ratio.
- Same components, spacing, radii (`AppRadius`), type scale (`app_text_styles`) as dark. Shadows allowed in light (cards on white need elevation or a border); no new components.
- Light theme backgrounds: avoid pure #FFFFFF page backgrounds with pure black text; tint toward lavender; keep the brand gradient feel on the splash/onboarding/auth hero (gradient endpoints are roles).
- Touch targets >= 48 dp; mock data must use realistic INR amounts.
- Must also work with text scale 1.3 (show one page).

## Deliverables (under `design/theme/`)
1. `design/theme/index.html`: links to every page, dark and light side by side.
2. One HTML (or SVG) mockup per design ID: `ux-theme-<n>-<slug>.html`, self-contained, using CSS variables named exactly as the roles so the Frontend Dev can copy values; both themes via `[data-theme="dark|light"]`.
3. `design/theme/tokens.md`: the token table: role | dark hex (or rgba) | light hex (or rgba) | where used | pairs checked with ratio (dark and light) | pass/fail | derived? Also the toggle states and persistence behaviour as written in THEME_DESIGN_DECISIONS.md (do not redesign persistence).
4. `design/theme/notes.md`: design rationale, deviations from dark, open questions, any OWNER DECISION PENDING.
5. An updated row for each design ID in `UIUX_REVIEW_TRACKER.md` (status moves Draft -> In review).

## Process
1. The rows UX-THEME-1..13 exist in `UIUX_REVIEW_TRACKER.md` with status Draft (Not started). Work in your own worktree/branch `design/theme`; edit only your rows and append review-round rows at the end of the second table.
2. Deliver UX-THEME-1 (tokens) and UX-THEME-2 (toggle) FIRST and set them In review: everything else depends on them. The CTO reviews and sets Approved or Changes requested with concrete feedback in the review-rounds table; you reply with a new version number (v2...) in the same table.
3. Then pages in this order: 4, 7, 11, 12, 3, 5, 6, 8, 9, 10, 13. Pages may be submitted in batches; each is reviewed individually.
4. Only Approved designs go to the Frontend Dev. The UI Tester verifies the build against the approved version exactly (the design version number is recorded in the Implemented-in column).
5. CTO review criteria: dark unchanged; every contrast pair listed and passing; no brand hex changed; consistent roles (no stray colours); all states shown; realistic content; accessible toggle.
