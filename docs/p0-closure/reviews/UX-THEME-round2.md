# CTO review, round 2: UX-THEME-1 v1.1, UX-THEME-4 v1, UX-THEME-7 v1
Reviewed on design/theme tip 9242e94 (read-only). I re-ran `node design/theme/contrast.js`: Light 0 failures; section DARKA11Y = 118 pairs, all PASS, 0 failures. The remaining FIND lines in the output belong to the "DARK" (today) and "DARK-TODAY" sections, which document the pre-fix findings only.

## Verdicts
- **UX-THEME-1 v1.1: APPROVED.** The Frontend Dev may apply the dark a11y values.
- **UX-THEME-4 Register/Login v1: APPROVED.**
- **UX-THEME-7 Home v1: APPROVED.**
No changes requested.

## Decisions on the 5 questions
1. D-5 at 58%: APPROVED. Dark `textTertiary` = white 58% (4.83:1 worst case; 55% was 4.48:1 on the Home summary card). Supersedes the 55% in round 1.
2. D-7: APPROVED. Dark accent-pill label = `textPrimary`, icon stays lavender; no new role.
3. Lockout banner as amber `warningContainer`: APPROVED (a throttle is not an error). Keep the server message, icon + text, liveRegion announced once, countdown semantics once per minute, announce "You can try logging in again" when re-enabled.
4. Auth fields: keep the full 560 px column width (one layout constant `BmLayout.maxContentWidth` = 560, no separate 440 cap). Revisit only if the UI Tester or owner finds it too wide.
5. Home empty-state copy: APPROVED ("No spending yet" / "No transactions yet. Add your first expense to see it here."). Mock amounts shown as ₹ with Indian grouping; the build must use `formatInr` (FE-021).

## Implementation notes for the Frontend Dev
- Dark a11y values (v1.1, as in roles.js DARKA11Y): `borderStrong` white 38%, `textTertiary` white 58%, bottom nav active = `accentText`, focused field border = `focusRing` 2 px, danger/success pills use `dangerText`/`successText`, accent pill label `textPrimary`. Apply these in a SEPARATE commit from the dark-identical `BmColors` refactor so the refactor stays reviewable as pixel-identical.
- The lockout button and the OTP resend countdown share one widget (UX-THEME-4/5).
- Over-budget and empty states on Home are built to UX-THEME-7 states exactly; progress bars have `progressbar` semantics with a value label.

## Which designs the Frontend Dev may implement now
- UX-THEME-1 v1.1 and UX-THEME-2 v1 (BmColors, light instance, Appearance row/sheet, persistence, web pre-paint).
- UX-THEME-4 (Register/Login incl. lockout and offline states) and UX-THEME-7 (Home incl. over budget, empty, 560 px column).
- Everything else (pages 11, 12, 3, 5, 6, 8, 9, 10, 13) waits for its Approved design; until then those pages inherit roles only and are not signed off.
The UI Tester verifies builds against v1.1 / v1 exactly and records the version in the tracker's Implemented-in column.

## Next from the designer
11 Profile, 12 Edit-profile dialog (batch 2), then 5 OTP (with resend countdown and 429), 6 Forgot/Reset, 3 Splash/onboarding, then 8, 9, 10, 13.
