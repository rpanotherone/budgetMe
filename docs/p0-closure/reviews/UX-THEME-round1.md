# CTO review, round 1: UX-THEME-1 (tokens/palette) and UX-THEME-2 (theme toggle), v1
Reviewed 2026-10-13 on branch design/theme (commits 1520907, e2f5cde): roles.js, contrast.js (re-run), tokens.md, notes.md, mockups. The designer's branch was not edited.

## Verdicts
- **UX-THEME-1 v1: APPROVED** (light values, role set, derived shades). Follow-up required, not blocking the light implementation: v1.1 for the dark accessibility column (see D below).
- **UX-THEME-2 v1: APPROVED** as designed. Two small clarifications below, no new version needed.

## What I verified
- Re-ran `node design/theme/contrast.js`: LIGHT failures 0; every FIND is a dark-theme pair (36 FIND lines, all dark or "dark today"). Hand checks: #5B21D9 on #FFFFFF 7.88:1 (L=0.0832); #837CA0 on #FFFFFF 3.92:1 (L=0.218); #92400E on white 7.09 (script); white on brand #6C2EFA 6.16:1. All agree with the script.
- Dark column equals today's AppColors (background #0F0A1E, surface #1A1030, surfaceHigh #251840, text white / 70% / 45%, border 12%, field 10%, card 8%, cardHigh 13%, brand/brandDeep/lavender/amber/danger/success hexes). Dark text roles (#FCD34D, #FCA5A5, #6EE7B7, #FDE68A, #3B2F0B) are values already used raw in code, so naming them changes no pixel. Brand hexes #6C2EFA, #0F0A1E, #F59E0B, #A78BFA unchanged everywhere (amber and lavender only appear as derived light shades for text/graphics).
- 27 roles + 5 added roles complete for the widget kit; no stray colours expected.
- Toggle: row after Language in Profile > Preferences, bottom sheet with 3 radio rows + previews, instant apply, 250 ms lerp (0 with reduce-motion), a11y labels and keyboard behaviour: feasible with `BmColors.lerp`, Flutter `RadioGroup`/`RadioListTile`, `MediaQuery.disableAnimations`.

## Decisions on the designer's 7 questions
1. Five added roles (focusRing, warningContainer, onWarningContainer, brandContainer, brandContainerBorder): APPROVED; they become part of `BmColors`.
2. Derived amber #C2620A and violet #5B21D9 for light (also #92400E, #065F46, #059669, #A31B1B, #4A4466, #59527A, #837CA0): APPROVED as derived shades, not brand-hex changes. OWNER DECISION PENDING (default: accept). Implementation proceeds on the default.
3. Save-failure: inline alert in the sheet, theme still applies for the session: APPROVED (not silent). Copy as written. The alert must have `liveRegion` semantics.
4. Dark findings D-1..D-6, keep default dark pixels for the refactor; the accessibility fixes go in as a SEPARATE commit under FE-023/A7 after designer v1.1, brand hexes untouched:
   - D-1 approved: dark `borderStrong` for input/OTP/outlined-button/radio boundaries = white at 38% (minimum computed 35%); `border` (decorative) stays 12%.
   - D-2 approved: BmBottomNav active label and icon use `accentText` (dark #A78BFA 6.0:1; light #5B21D9) instead of brand.
   - D-3 approved: focused text-field border uses `focusRing`, 2 px.
   - D-4 approved: dark pill text uses `dangerText`/`successText` (and `accentText` pills see D-7).
   - D-5 approved in principle: dark `textTertiary` rises to white at 55% (the computed minimum on fieldOnCard); designer must verify on every surface including summary cards.
   - D-6: guidance only (never use brand as text on dark), no code change.
5. Sheet stays open after selection, no Done: APPROVED.
6. Row after Language; no quick toggle in the Home header: APPROVED.
7. Wide-screen app column 560 px: APPROVED provisionally; one constant `BmLayout.maxContentWidth = 560` (also the fix for FE-022); confirm with UX-THEME-7.

## Feedback for v1.1 (designer; does not block the light implementation)
1. Add a "dark a11y v1.1" column to roles.js/tokens.md/mockups with the approved D-1..D-5 values, re-run contrast.js, and show before/after for input, OTP box, bottom nav, pill, caption.
2. New finding not listed as D-x: dark `accentText` on `accent@18% over card` is 3.99:1 (script FIND). Propose a fix (for example use `textPrimary` for text in the accent pill over cards, or a stronger tint); call it D-7.
3. Dark summary-card caption (`textTertiary` on brandContainer): 3.93 and 3.46 today; confirm they reach 4.5 with the new 55% tertiary, else use `textSecondary` there.
4. In UX-THEME-2, state that Flutter must announce "Light theme applied" via `SemanticsService.announce` (polite) and that selection by arrow keys changes the mode immediately (radio behaviour) so the previews/lerp must not stutter: keep thumbnails static as designed.
5. Keep currency as rupee sign in all mockups (already done).

## Pages and order, and the green light
- Next pages in the designer's proposed order, which I accept: 4 Register/Login, 7 Home (with the 1200 px frame, confirms column width), 11 Profile, 12 Edit-profile dialog, then 3, 5, 6, 8, 9, 10, 13. Submit in batches of 2-3; UX-THEME-5 must show the resend countdown and 429 banner; UX-THEME-4 must show the login-lockout banner/countdown (BE-042) and offline banner.
- **GREEN LIGHT for the Frontend Dev** for everything that depends only on UX-THEME-1/2: `BmColors` (27+5 roles, dark = today), `context.bm`, builders, `themeModeProvider` + shared_preferences + web pre-paint script, the Appearance row and sheet, and the light instance with the approved values. The dark a11y fixes wait for v1.1 approval. Per-page light polish (page-specific layouts, shadows, empty states) waits for each page's Approved design; until then the page just inherits roles and is not signed off by the UI Tester.
- Implemented-in column records the design version (v1 for UX-THEME-1/2; v1.1 once approved).
