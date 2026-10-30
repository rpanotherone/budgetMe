# UI design conformance (UX-THEME-1..13) and fix re-verification

Build under test: `test/ui` = `feature/ui-functionality` 50b5c42 + `v_0.0.1` f0bd470, release web build (Chrome, real backend jar of
v_0.0.1, in-memory stores, scratch DB). Captured by `frontend/e2e-ui/specs/conformance.spec.js` (dark and light x 390 and 1024; light/dark
via the OS colour scheme = "System default", plus the Appearance sheet). Screenshots and side-by-side montages (design frame left, build
right) are NOT committed; they are in
`C:\Users\rpano\AppData\Local\Temp\claude\d--allData-projects-BudjetMe\acaed9dc-5f74-47ac-a864-3caf70392aef\scratchpad\ui\conf\`
(`conf-<ux>-<state>-<theme>-<width>.png`) and `...\scratchpad\ui\mont-ux<N>-<theme>.png`. Design frames: `design/theme/shots/ux<N>-<theme>.png`.
Fonts differ (design frames were rendered with a system sans, the app uses Roboto); that is not counted as a deviation.

## Per design

| UX-THEME | Page | Verdict | Deviations (bug rows) |
|----------|------|---------|-----------------------|
| 1 | Tokens / roles | MATCHES | Both themes: 21 role pairs each pass AA in `frontend/test/ui/contrast_test.dart` (text 4.5, icons/focus/boundaries 3). Dark active nav uses accentText (FE-050 fixed); dark borderStrong passes 3:1 (FE-051 fixed); textTertiary passes (FE-049 fixed). Dark pixels: the dev's committed dark goldens are the baseline; my own goldens were re-captured on this build. |
| 2 | Appearance toggle | DEVIATIONS | FE-065 (High): choice never persisted on the web build, "Couldn't save your choice" shows on every selection, no `flutter.budgetme.themeMode` in localStorage, reload reverts. FE-066: sheet container stays dark after switching to Light (illegible title). FE-068: no drag handle, radio left / preview right (design: preview left, check circle right). Works: row after Language, sheet System/Light/Dark with radio semantics, instant apply, sheet stays open, save-failure alert. "Light theme applied" announcement not detectable in the DOM (needs screen reader). No-flash on reload could not be confirmed because persistence fails (pre-paint script reads the missing key). |
| 3 | Onboarding | MATCHES | Slides 1 and 2 compared in both themes: logo, skip, tile, headline, chips, indicator, buttons. (Dev listed it as pending; nothing found.) |
| 4 | Register / login | DEVIATIONS (minor) | FE-064 lockout countdown 15:00 for Retry-After 891 s (design: mm:ss from Retry-After); FE-067 lockout banner single bold line (design: title + body); FE-071 copy "Invalid username or password" (design "Invalid email, phone or password."). Matches: layout, field errors with icon + dangerText, strength meter, banner colours, 48 px controls, lockout flow against the real backend (10 wrong logins -> 11th = 429, banner + disabled countdown button, typed values kept). |
| 5 | OTP | DEVIATIONS | FE-072 (structure/copy), FE-073 (back control style), FE-063 (OTP input has no accessible name, axe critical). Resend countdown works against the real backend rules (30 s, label updated every 10 s, send disabled while counting). |
| 6 | Forgot password | MATCHES (minor) | FE-073 only (filled back circle instead of plain arrow). Stepper, icon tile, copy, buttons match. |
| 7 | Home | PENDING BUILD (partial) | Matches: greeting header, summary card, stat cards, AI insight, categories, FAB. Open vs design: Spent/Left row centred (design space-between), caption "of ₹10,000" (design "₹10k"), header band height. Bottom nav has 4 tabs by CTO decision FE-042 (design frame shows 5). Not logged as bugs (dev: v1.1 extras pending). |
| 8 | Transactions | PENDING BUILD | Build has a flat summary strip and flat rows; design has 3 summary cards, grouped row cards, chips Dining/October. |
| 9 | Add expense | PENDING BUILD | Form exists (Income/Expense, amount, category, date, plan, note, recurring, receipt, Save disabled until valid); frame-by-frame comparison deferred until the dev reports UX-THEME-9 done. |
| 10 | Budget plan | PENDING BUILD | Editor sheets / Review step / unallocated banner not built (dev). |
| 11 | Profile | MATCHES (minor) | FE-075 (row copy "Notification preferences" vs "Notifications"; biometric icon). Header gradient, avatar ring, badges, stats strip, sections, switch, Sign Out and the 560 px column (FE-022 verified at 1440: content span 560 px) match. |
| 12 | Edit profile | DEVIATIONS (minor) | FE-074 (outlined Material fields vs filled inset-label fields; raw phone). Inline "Enter your full name." works (FE-014 verified); Escape/Cancel close. |
| 13 | Categories master | PENDING BUILD | Add-category form, hover rows, swatches not built (dev). |

## Verdict per bug id (this pass)

| ID | Verdict | Evidence |
|----|---------|----------|
| FE-013 | VERIFIED FIXED | Transactions + opens Add expense (pushed page; URL hash does not change), Close returns. e2e UI-N8 |
| FE-014 | VERIFIED FIXED | blank name: inline "Enter your full name.", dialog stays, input kept (browser probe) |
| FE-015 | VERIFIED FIXED | toggle changes URL to `#/register?mode=login` |
| FE-016 | VERIFIED FIXED | offline at a deep link -> banner + Retry -> lands on `/profile` |
| FE-018 | PARTLY FIXED | "See all transactions", Edit allocation rows and some pickers still show no visible change in the sweep (UI-N12 skipped as FE-018); see UI_TEST_REPORT |
| FE-019 | VERIFIED FIXED (form) | Add Expense is a real form; Save disabled until valid; submit is backend work |
| FE-020/021 | PARTLY VERIFIED | ₹ with Indian formatting, relative dates and current month seen; loading/empty/error states need mock failures (not run) |
| FE-022 | VERIFIED FIXED | 560 px column at 1440 |
| FE-025 | VERIFIED FIXED | real light theme and BmColors roles exist (`buildLightTheme`) |
| FE-029 | ACCEPTED (documented) | not testable |
| FE-040/041/043/044/045 | VERIFIED FIXED | layout_matrix: all overflow cases pass at 8 widths, landscape and 1.3x/2.0x text; only Investments at 2.0x (deferred page) skipped |
| FE-042 | PARTLY FIXED | 4-tab nav only on tab pages (e2e UI-N5 pass); entries Home bell -> Notifications and Profile Sync status row work; deferred pages deep-link only. STILL OPEN: FE-061 (Notifications and Sync status have no back control) |
| FE-046 | VERIFIED FIXED | nav items >= 44 px (UI-A3) and named "Budget plans"/"Transactions" |
| FE-047 | VERIFIED FIXED | add-expense "Close", back buttons, export switches named; axe clean except FE-063/FE-070 |
| FE-048 | VERIFIED FIXED | "Enter a valid email address." inline |
| FE-049/050/051 | VERIFIED FIXED | contrast tests both themes |
| FE-052 | VERIFIED FIXED | UI-F7 passes (one request) |
| FE-053 | STILL BROKEN | DOM inputs: autocomplete `off` for name/phone/password; OTP input unnamed, no one-time-code; two inputs per field |
| FE-054 | STILL BROKEN (DOM level) | error text is not inside an aria-live/alert element; screen-reader behaviour unverified |
| FE-055 | VERIFIED FIXED | logo exposed as image "BudgetMe" |
| FE-056 | VERIFIED FIXED | UI-A8 passes: Enter submits login |
| FE-057 | VERIFIED FIXED | copy "Enter a valid phone number, for example +919876543210."; message truncated with an ellipsis at 390 px (FE-069) |
| FE-060 | STILL BROKEN (intermittent) | Tab skips email/password and visits name/phone twice (UI-A7) |

New bugs this pass: FE-061..FE-066 (earlier), FE-071..FE-075 (conformance). Pending-build items are not bugs until the dev's next commits.
