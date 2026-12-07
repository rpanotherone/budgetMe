# Spenticals UI test report

Tested: branch `test/ui` merged with `v_0.0.1` (code identical to P0 hardening `c0e641d` + docs). Release web build served on
:8099, backend on :8089 (scratch DB, in-memory stores). Case catalogue: `docs/TEST_CASES_UI.md`. Bug rows: `BUG_TRACKER.md`
section B (FE-040..FE-060) and section C (INT-010, INT-011). Screenshots (218 PNG: every screen at 8 widths + landscape,
keyboard, scroll-end, baselines) are NOT committed; they are in
`C:\Users\rpano\AppData\Local\Temp\claude\d--allData-projects-BudjetMe\acaed9dc-5f74-47ac-a864-3caf70392aef\scratchpad\ui\shots\`
(names: `layout-<screen>-<width>.png`, `scrollend-*`, `keyboard-*`, `baseline-*`, `forms-*`).

Feature pages other than auth/profile are static mock-ups; mock data is not reported.

## Results

| Layer | Command | Result |
|-------|---------|--------|
| flutter analyze | `cd frontend; flutter analyze` | No issues found |
| Flutter widget/golden/contrast/semantics (all) | `flutter test` | 440 passed, 85 skipped (known bugs, ids in test names), 0 failed. Existing 119 + `test/ui`: layout_matrix 182 pass/52 skip, semantics 46/9, navigation_forms 54/17, contrast 14/7, golden 22/0 |
| Playwright, Chrome (all 5 specs) | `npx playwright test --project=chrome` | 57 passed, 15 skipped (fixme, known bugs), 0 failed |
| Playwright, Firefox (19-case subset) | `--project=firefox --grep ...` | 23 passed, 0 failed |
| Playwright, Edge (subset) | `--project=msedge` | 22 passed, 1 failed: UI-A7 Tab order (FE-060, now fixme on msedge) |
| Playwright, WebKit (subset) | `--project=webkit` | 8 passed, 7 failed: browser crashed on launch twice; typing via `keyboard.insertText` never reached Flutter fields (register/login did not proceed). Treated as WebKit-automation limitation, NOT verified: manual Safari check needed |

Cross-browser differences: Edge Tab order (FE-060). Firefox identical to Chrome on the subset. Chromium bundled build installed but
Chrome/Edge channels were used for speed.

Performance (Chrome, localhost, cold cache): first interactive screen 5.8 s, 4.7 MB transferred (main.dart.js 3.1 MB,
canvaskit.wasm 1.65 MB, Roboto woff2 63 KB fetched from fonts.gstatic.com - FE-058). Scrolling Home/Transactions: p95 frame 17 ms,
0 frames over 50 ms. Console: zero uncaught exceptions, zero console errors and zero failed requests on all 19 screens and on
dialog/FAB/nav interactions (UI-C1/C2 pass). Release builds do not print RenderFlex overflows, so overflow is authoritative in the
Flutter widget layer (real Roboto font).

## Findings by severity

Medium
- FE-040 Onboarding overflows <= 390 px and landscape (BmButton Row, `core/widgets/buttons/bm_button.dart:46`, label not Flexible). Repro: `flutter test test/ui/layout_matrix_test.dart` (skipped keys `layout:/@320..390`). Screenshot `layout-onboarding-320.png`.
- FE-041 Sync status + Notifications overflow on phones (same Row). `layout-sync-status-360.png`, `layout-notifications-360.png`.
- FE-042 Dead ends and orphan pages: 9 screens have no working way out; OTP has no back; Groups lacks the bottom nav; the 8 feature pages are not reachable from any control. Repro: `UI-N5/N9/N10`.
- FE-045 2.0x text scale: nearly all screens overflow, primary labels clipped (`Create Account` label ends at 428 px on 360 px). Repro: layout_matrix UI-T1, navigation_forms UI-T2.
- FE-046 Bottom-nav targets 38-50 x 39 px and not announced as buttons/selected. `semantics_test UI-A3 /home`.
- FE-047 Unlabeled controls: add-expense close, budget-plan back, 4 export switches (axe serious). `UI-A1/A2`.
- FE-050 Brand purple on dark surface 2.66:1 (active nav icon/label), focus border 2.94:1. `contrast_test c15-c17`.
- FE-052 Double click on Create Account sends 2 register requests. `UI-F7`.
- FE-054 Error banner not a live region. `UI-A5`.
- FE-056 Enter does not submit login/register. `UI-A8`.
- INT-010 / INT-011 (backend): any phone string accepted; duplicate phone returns 500 "Unexpected error".
- Existing, re-confirmed by tests: FE-013 (Transactions + does nothing), FE-018 (See all, Continue to Review, Save Expense, Send reminders, Generate Export, Budget-plan back do nothing), FE-019.

Low / Info
- FE-043 Profile landscape overflow; FE-044 overflow at 1.3x text; FE-048 no email validation; FE-049 tertiary text 4.07-4.48:1;
  FE-051 field border 1.40:1; FE-053 duplicate inputs per field + autocomplete off (password managers); FE-055 logo without alt;
  FE-057 no phone validation; FE-058 Roboto from Google CDN; FE-059 32 px buttons in desktop-density web; FE-060 Edge Tab order.

Passing contrast pairs: white on brand 6.16, white on surface 18.1, textSecondary 9.2, lavender 6.65, amber 8.42, success 7.13, danger 4.81.

## Per-screen status

| Screen | Status | Issues |
|--------|--------|--------|
| Onboarding `/` | issues | FE-040, 044, 045, 055 |
| Splash | PASS | transient, redirect rules covered by existing router tests |
| Register / login `/register` | issues | FE-045, 048, 050, 051, 052, 053, 054, 055, 056, 057 |
| OTP `/otp` | issues | FE-042 (no way back), 053; dev OTP card + verify flow PASS |
| Forgot / reset `/forgot-password` | issues | FE-044, 045; flow PASS |
| Home | issues | FE-018 (See all), 046, 045 |
| Budget plan | issues | FE-018 (back, Continue), 044, 045, 046, 047 |
| Add expense | issues | FE-019, 047, 045 |
| Transactions | issues | FE-013, 046, 045 |
| Sync status | issues | FE-041, 042, 044, 045, 018 |
| Notifications | issues | FE-041, 042, 044 |
| Investments | issues | FE-042, 045 |
| Loans | issues | FE-042, 045, 018 |
| Groups | issues | FE-042 (no bottom nav, orphan), 045, 018 |
| Categories | issues | FE-042, 045 |
| Reports | issues | FE-042 |
| Export | issues | FE-042, 047 (switches), 045, 018 |
| Icon manager | issues | FE-042, 044 |
| Profile | issues | FE-043, 046 |
| Edit-profile dialog | PASS | opens prefilled, Cancel, Escape, save, no exception |

## Remains manual / not covered

Real device safe areas and soft keyboard, screen readers (TalkBack/VoiceOver), Safari/WebKit (see above), slow-network and
offline-first behaviour of the font fetch, light theme (not built yet), pixel goldens with real fonts (goldens use Ahem).
Planned checks once the Frontend Dev's branch lands: light/dark theme + toggle (persistence, no flash on reload, AA contrast
for both themes, dark pixels unchanged vs the committed goldens), OTP 429 countdown, loading/empty/error states, Add Expense
form, ₹ formatting, match to approved UX-THEME designs.
