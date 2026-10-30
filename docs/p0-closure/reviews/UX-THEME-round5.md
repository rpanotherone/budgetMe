# CTO review, round 5: UX-THEME-3, 8, 9, 10, 13
Reviewed on design/theme tip 6fd46e4 (read-only). Re-ran `node design/theme/contrast.js`: Light-theme failures 0; FIND lines appear only in the "DARK" and "DARK-TODAY" sections (the documented pre-fix values), none in darkA11y.

## Verdicts
- UX-THEME-3 Splash + onboarding v1: APPROVED with the owner-visible parts marked below.
- UX-THEME-8 Transactions v1: APPROVED.
- UX-THEME-9 Add expense v1: APPROVED with one change (Description optional).
- UX-THEME-10 Budget plan v1: APPROVED with one change (alert thresholds 75/80/90).
- UX-THEME-13 Master page (Categories) v1: APPROVED.

## Decisions
- Glyph tone rule (light): glyphs on a tinted tile use the *Text role in light, dark unchanged. APPROVED; implemented as a `BmColors` helper (e.g. `bm.glyphOn(accentRole)`), no new colour.
- `chartBlue` (dark #93C5FD already used raw; light #1D4ED8 derived): APPROVED as the first member of the reserved `chartPalette`. Derived light shade: OWNER DECISION PENDING (default: accept), same status as the other derived shades.
- D-9 (active onboarding step dot): APPROVED, use `accentText` (dark and light). D-8 unchanged (switch thumb = `background`).
- Splash: the richer gradient hero (logo mark, wordmark, ring spinner, "Restoring your session..." with the slow-start caption, wider active dot) is a visible change to the shipped splash: OWNER DECISION PENDING (default: accept the richer splash, since the splash and the onboarding hero must be redone for light anyway). If the owner declines, the Frontend Dev keeps the current plain visuals with theme roles only. Frontend implements the default.
- Transactions: neutral Expense chip and ring + check on the selected chip: APPROVED. Sign + colour + tile for amounts.
- Add expense: Description is OPTIONAL (the DB column is nullable and the Phase 2 design only uses it for AI category suggestion); required fields are Amount (greater than zero) and Category. Label "Description (optional)"; update the mock and validation copy accordingly.
- Budget plan: the Review step's spent-vs-allocation numbers are MOCK for P0 closure; real data comes from module 4 (Budget allocations + summary). Alert thresholds: use the owner's original Phase 2 design: 75 / 80 / 90 %, default 80 (matching `alert_threshold_pct` and the "Alert at 80%" copy); drop the extra 50 %. The threshold tick on the review bars is drawn at the chosen value.
- Categories colour storage (decision for module 2, Categories, P1): store a PALETTE KEY (red, amber, green, lavender, blue, brand), not a hex, so every colour resolves to dark and light variants through `BmColors`/`chartPalette`; icon names likewise by key. The backend column is a short validated key (not free hex); module 2 migrates and validates. For P0 closure the frontend keeps its mock data and renders keys through the palette helper.

## Frontend Dev may implement now
UX-THEME-3, 8, 9, 10, 13 as approved (with the Description-optional and 75/80/90 changes), plus everything approved in rounds 1-4. The UI Tester verifies each against the approved version.

## Remaining design work before P0 can close
None blocking. Required housekeeping for the Designer: (1) a v1.2 tokens table with D-8, D-9, `chartBlue` and the glyph rule; (2) update UX-THEME-9 (Description optional) and UX-THEME-10 (75/80/90) mockups as v1.1 notes; (3) mark all UX-THEME rows Approved with versions in `UIUX_REVIEW_TRACKER.md` (the CTO adds the review-round rows at merge). Anything the UI Tester finds in the build that deviates is a build bug, not a design task. P1 Groups designs start after P0 closure.
