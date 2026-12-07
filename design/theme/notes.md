# Theme design notes (UX-THEME-1 and UX-THEME-2, v1, In review)

Files: `ux-theme-1-tokens.html`, `ux-theme-2-toggle.html`, `tokens.md` (generated), `roles.js` (values), `contrast.js` (ratios), `build.js` (generator), `src/` (templates), `shots/`.
Open the HTML at 390 px and 1024 px; both themes are shown side by side. Run `node design/theme/contrast.js` to re-verify; `node design/theme/build.js` regenerates the pages and `tokens.md` after editing `roles.js`.

## What was studied
`resources/`: budget_system_design, phase1 + phase2 UI/UX (phone frames, the dark palette, `--brand-light:#EEE8FF`), masters_all (pill/card/row patterns), brand_logo (light lockup: "Spent" in #0F0A1E, "icals" in #6C2EFA; tile.light #F4F0FF), exact_loader, icon_sequential_loader, logo.svg, project_analysis, system_design.docx text. Code: `core/theme` (AppColors, AppRadius 8/10/12/14/18, AppSpacing 4..24, AppTextStyles, buildSpenticalsTheme), all `core/widgets` (BmScreen, BmCard, BmButton, BmPill, BmTextField, BmOtpBoxes, BmBottomNav, BmSettingsTile, BmStepIndicator, BmLogo, master widgets), Home and Profile pages, the offline banner, and a grep of every raw `Color(0x...)`.

## Rationale (light = exact counterpart of dark)
- Same layout, radii, spacing, type scale, components; only colour roles differ.
- Depth: dark uses translucent white veils; light uses opaque white cards + 1 px `border` + a purple-tinted `shadow`. White only appears on raised surfaces and cards, never as a page background (page = lavender-tinted `surface` #F8F6FF over `background` #F4F0FF, the brand sheet's own light tile).
- Text: midnight #0F0A1E (not black) for primary; violet-tinted greys for secondary/tertiary.
- Brand hexes untouched. Where brand colours fail on light (lavender 2.7:1, amber 2.0:1) they remain fills/tints/logo, and derived darker shades carry text and meaningful graphics. Derived colours are labelled in `tokens.md` and the palette page.
- Roles that act as text must never be the brand fill: dark text-colours are the pastel values the code already uses raw (#FCD34D, #FCA5A5, #6EE7B7), now named `amberText`, `dangerText`, `successText`.

## Deviations from the CTO brief (please confirm)
1. Five roles added beyond the 27: `focusRing`, `warningContainer`, `onWarningContainer`, `brandContainer`, `brandContainerBorder` (reasons in `tokens.md`). Dark values equal today's raw colours.
2. `borderStrong` is the boundary role for inputs, OTP boxes, outlined buttons (3:1). In dark its value equals `border` so dark pixels do not change (this fails 3:1, finding D-1).
3. The CTO's suggested #B45309 amberText was replaced by #92400E (the suggestion passes on white at 5.0 but drops to 4.25 on cardHigh and 3.9 on its own pill tint). #4A4466 / #59527A are the light secondary/tertiary neutrals; tertiary is deliberately darker than a literal 45 % because captions are 10-12 px.
4. Selection uses `accentText` (not `brand`): brand on the dark raised surface is only 2.66:1, so a brand-coloured radio would fail 3:1 there.
5. Currency is drawn as the rupee sign with Indian grouping (the app currently prints "Rs"; the owner decision says rupee sign).

## OWNER DECISION PENDING (default: keep brand hex, add derived shades)
- Light `amber` fill = derived #C2620A (logo and dark surfaces keep brand #F59E0B).
- Light `accentText` / `focusRing` = derived #5B21D9 (lavender #A78BFA stays as fill/tint/logo).
No brand hex is changed anywhere.

## Findings in the existing dark theme (not changed; see tokens.md D-1..D-6)
D-1 input/OTP boundaries 1.4:1; D-2 bottom-nav active label/icon 2.66:1; D-3 focused field border 2.25:1; D-4 danger/success pill text 3.2/4.4:1; D-5 textTertiary 3.6-4.3:1 on cards/fields/nav; D-6 brand as text/lone icon on dark 2.0-2.9:1. Each has a proposed fix; applying any of them changes dark pixels and needs approval.

## UX-THEME-2 layout and behaviour
- Entry: fourth row "Appearance" in Profile > Preferences (after Language), `BmSettingsTile` with `brightness_6` icon on a lavender tint; subtitle = current mode. Row min height 56, chevron right.
- Sheet: modal bottom sheet, `surfaceHigh`, top radius 18, handle, title "Appearance", close button (48 dp), help text, three radio rows (64 px min height, 8 px apart). Max width 480 centred on wide screens, max height 92 %, scrolls at large text.
- Copy: title "Appearance"; help "Choose how Spenticals looks. System default follows your device setting."; rows "System default" / "Matches your device setting", "Light" / "Always light", "Dark" / "Always dark"; error "Couldn't save your choice. It's applied for now, but may reset the next time you open Spenticals."
- Selecting applies instantly; the sheet stays open and restyles live; closing by close button, scrim tap, drag down or Back. No Done button (nothing to confirm).
- States: row default / hover (web) / pressed / keyboard focus; radio row default / hover / pressed / focus / selected / selected+focus; close button default / pressed / focus; error (inline alert). No disabled state exists.
- Animation: 250 ms easeInOut `BmColors.lerp` on every role; 0 ms with reduce-motion. The thumbnails are fixed (drawn with `BmColors.dark/light` directly), not themed.
- Accessibility: row semantics label "Appearance, System default" (button, hint "Opens appearance options"); sheet is a route scope labelled "Appearance"; options are a radio group, each labelled "System default, Matches your device setting", announced as radio, selected / not selected, "1 of 3"; after a change announce "Light theme applied" (polite). Selected state = check mark + filled radio + border + heavier weight. Targets 48 dp or more. Focus ring 2 px `focusRing`, 2 px offset, 3:1 or better on every surface (6.5:1+ light, 4.0:1+ dark). Arrow keys move and select, Space/Enter select, Esc closes (web/desktop). All text pairs listed in `tokens.md` pass in light; dark pairs used by the new sheet pass (description uses textSecondary, not tertiary).
- Responsive 360-1024: sheet spans full width up to 480; below 360 the rows keep 12 px padding and the label wraps (no fixed heights). 1024 frame shows the app column on `background`. Text scale 1.3 frame included (rows grow, nothing clipped).

## Persistence (unchanged from THEME_DESIGN_DECISIONS.md)
`shared_preferences`, key `spenticals.themeMode`, read before the first frame, silent fallback to System default, not reset by sign-out. Web pre-paint colours: dark #0F0A1E, light #F4F0FF (`background`), plus `theme-color` and `color-scheme`.

## Questions for the CTO / owner
1. Approve the five added roles (focusRing, warningContainer, onWarningContainer, brandContainer, brandContainerBorder)?
2. Owner: accept derived amber #C2620A and derived violet #5B21D9 for the light theme (brand hexes unchanged)?
3. Save-failure behaviour: inline alert in the sheet, theme still applies for the session. OK, or silent?
4. Dark findings D-1..D-6: keep dark pixel-identical (default) or approve any of the proposed fixes? Tell me which and I will update the roles.
5. Sheet stays open after selection (live preview, no Done button). OK?
6. Appearance row placed after Language; no quick toggle in the Home header. OK?
7. Wide-screen app column width: shown at 560 px here; to be fixed with UX-THEME-7.

## Proposed order for UX-THEME-3..13
Per the brief: 4 (Register/Login), 7 (Home, incl. 1200 px frame), 11 (Profile), 12 (Edit-profile dialog), 3 (Splash + onboarding), 5 (OTP), 6 (Forgot/Reset), 8 (Transactions), 9 (Add expense), 10 (Budget plan), 13 (Master page). Category/chart colours (`chartPalette`, blue-300 is 1.8:1 on white) get light variants with 8, 10 and 13.

## v1.1 (after CTO round 1: both v1 APPROVED)
- CTO answers applied: 5 added roles approved; derived light shades approved (owner default: accept); save-failure alert approved with `liveRegion`; sheet stays open; row after Language; wide column 560 px (`BmLayout.maxContentWidth`), confirmed with UX-THEME-7.
- Dark a11y v1.1: see `tokens.md` section "Dark a11y v1.1" and `ux-theme-1-tokens.html#v11` (before/after frames + table, 109 pairs, 0 failures). D-5 uses white 58 % instead of the approved 55 % because 55 % leaves the Home summary card over the gradient at 4.48:1; please confirm. D-7 (dark accent pill 3.99:1): proposed label = textPrimary with a lavender icon, no new colour.
- UX-THEME-2: announce the new mode with `SemanticsService.announce` (polite); arrow-key selection changes the mode immediately; thumbnails static.
