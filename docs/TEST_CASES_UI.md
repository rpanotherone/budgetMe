# Spenticals UI test case catalogue

Scope: every route in `frontend/lib/app/router.dart` - onboarding `/`, splash, register/login `/register`, OTP `/otp`,
forgot/reset password `/forgot-password`, `/home`, `/budget-plan`, `/add-expense`, `/transactions`, `/sync-status`,
`/notifications`, `/investments`, `/loans`, `/groups`, `/categories`, `/reports`, `/export`, `/icon-manager`, `/profile`
and the Edit-profile dialog. Most feature pages are static mock-ups (hard-coded data); they are tested for layout,
navigation and accessibility, and the mock data itself is never reported as a bug.

Layers
- **FW** = Flutter widget tests, `frontend/test/ui/*_test.dart` (real Roboto font loaded; framework errors incl. RenderFlex
  overflow collected). Run: `cd frontend; flutter test test/ui`.
- **GD** = Flutter golden tests, `frontend/test/ui/golden_test.dart` + `frontend/test/goldens/` (Ahem font; guards layout/colour/structure).
- **PW** = Playwright specs against the release web build, `frontend/e2e-ui/specs/*.spec.js` (see its README).
- **M** = manual.

"Known bug" = the automated case asserts the correct behaviour and is skipped/fixme with the bug id (`FE-0xx`, see
`docs/UI_TEST_REPORT.md`, `BUG_TRACKER.md` section B). Widths: 320, 360, 390, 430, 600, 768, 1024, 1440 and landscape 844x390.

## 1. Layout and responsiveness

| ID | Screen | Viewport | Steps | Expected | Automated |
|----|--------|----------|-------|----------|-----------|
| UI-L1 | each of the 18 screens | 8 widths | open screen | no `RenderFlex overflowed`, no framework error | FW `layout_matrix_test.dart` (UI-L1 per route/width) |
| UI-L1w | all authenticated / all public screens | 8 widths | load in browser, walk every route by hash | no horizontal page scroll, no semantics box outside viewport, no overlapping controls (FAB excluded) | PW `layout.spec.js` "UI-L1 ..." |
| UI-L2 | each screen | landscape 844x390 | open screen | no overflow | FW `layout_matrix_test.dart` (UI-L2), PW `layout.spec.js` @landscape |
| UI-L3 | register, login, OTP, forgot | 390 wide, keyboard open (300 px inset / 520 px viewport) | focus the last field | focused field fully visible above keyboard | FW `navigation_forms_test.dart` UI-L3, PW `layout.spec.js` UI-L3 |
| UI-L4 | Home, Transactions, Profile, Budget plan | 360x640, 390x844 | scroll to end | last content not hidden by bottom nav / FAB | PW `layout.spec.js` UI-L4; FW `test/core/widgets/bottom_nav_fab_test.dart` (existing) |
| UI-L5 | Home/Transactions | 360-600 | FAB vs bottom nav | FAB does not cover nav items | existing `bottom_nav_fab_test.dart`; PW UI-L1w overlap rule |
| UI-L6 | all | any | device safe area (notch/home bar) | content inside `SafeArea` | M (needs a device); code review: `BmScreen`/`BmBottomNav` use `SafeArea` |

## 2. Text scale and accessibility

| ID | Screen | Viewport | Steps | Expected | Automated |
|----|--------|----------|-------|----------|-----------|
| UI-T1 | each screen | 360, 390 | system text scale 1.3 and 2.0 | no overflow | FW `layout_matrix_test.dart` (UI-T1) |
| UI-T2 | register, OTP, forgot, onboarding | 360x800 | text scale 2.0 | primary action label fully inside the screen | FW `navigation_forms_test.dart` UI-T2 |
| UI-A1 | all | 390 | axe-core audit of the semantics DOM | no serious/critical violations | PW `a11y.spec.js` UI-A1 |
| UI-A2 | all | 390 | list tappable semantics nodes | every one has a name | FW `semantics_test.dart` UI-A2, PW UI-A2 |
| UI-A3 | all | 390 | measure tappable rects | each >= 44x44 | FW `semantics_test.dart` UI-A3, PW UI-A3 |
| UI-A4 | all / register | 390 | nested tappable nodes with same name; text-field inputs | one node per control; one enabled input per field named by its label | FW `semantics_test.dart` UI-A4/A5, PW UI-A4 |
| UI-A5 | register | 390 | submit short password | error text inside a live region / alert | PW UI-A5 |
| UI-A6 | register, login, OTP | 390 | read `autocomplete` of inputs | name / email / tel / new-password / current-password / one-time-code tokens | PW UI-A6 |
| UI-A7 | register | 390 | Tab through the form | focus order = visual order, reaches show-password and submit | PW UI-A7 |
| UI-A8 | login | 390 | type credentials, press Enter | form submits | PW UI-A8 |
| UI-A9 | profile | 390 | open Edit profile, press Escape | dialog closes | PW UI-A9, FW UI-F16 |
| UI-A10 | onboarding | 390 | `prefers-reduced-motion: reduce` | app usable, no exception | PW UI-A10 |
| UI-A11 | app shell | any | `<html lang>`, `<title>` | language set, title "Spenticals" | PW UI-A11 |
| UI-A12 | theme | n/a | WCAG ratio of the 20 real colour pairs | text >= 4.5:1, non-text >= 3:1 | FW `contrast_test.dart` |

## 3. Navigation

| ID | Screen | Viewport | Steps | Expected | Automated |
|----|--------|----------|-------|----------|-----------|
| UI-N1 | all authenticated routes | 390 | signed out, open `/#/<route>` | redirected to onboarding/register | PW `navigation.spec.js` UI-N1 |
| UI-N2 | public routes | 390 | signed in, open `/#/register` | redirected to `/home` | PW UI-N2 |
| UI-N3 | all authenticated routes | 390 | deep link in hash form | opens that screen | PW UI-N3 |
| UI-N4 | Home, Plans, Txns, Profile | 390 | tap each of the 5 bottom-nav items | opens Home/Plans/Txns/Groups/Profile | FW UI-N4 (20 cases), PW UI-N4 |
| UI-N5 | the five top-level destinations | 390 | look for the bottom nav | present on every one (Groups too) | PW UI-N5 |
| UI-N6 | history | 390 | nav Txns, Profile; browser back/back/forward | follows history | PW UI-N6 |
| UI-N7 | Home / Add expense | 390 | FAB, then close (X) | `/add-expense`, then `/home` | FW UI-N7, PW UI-N7 |
| UI-N8 | Transactions | 390 | tap `+` | opens Add expense | FW UI-N8 (known bug FE-013), PW UI-N8 |
| UI-N9 | every non-root screen | 390 | look for bottom nav or tappable back/close | none is a dead end | FW UI-N9 (known bug), PW UI-N9 |
| UI-N10 | feature screens | 390 | tap everything on Home/Profile/Plans/Txns/Groups | each feature screen reachable from the UI | PW UI-N10 |
| UI-N11 | all | 390 | tap each back arrow / every button, compare state | does something (or is listed as a placeholder) | FW UI-N11/N12, PW UI-N11 (no-op list attached) |
| UI-N12 | profile | 390 | Sign Out, then open `/#/home` | back at entry screen, route locked | PW UI-N12 |
| UI-N13 | onboarding | 390 | Next x3, Get Started / Skip | opens `/register` | PW UI-N13 |
| UI-N14 | unknown route | 390 | open `/#/nope` | no crash | PW UI-N14 |
| UI-N15 | forms | 390 | Escape on Edit profile | dialog closes | FW UI-F16 |

## 4. Forms and states

| ID | Screen | Viewport | Steps | Expected | Automated |
|----|--------|----------|-------|----------|-----------|
| UI-F1 | register | 390 | submit empty | visible error, no navigation | FW UI-F1, PW UI-F1 |
| UI-F2 | register | 390 | type 'abc', 'abcdefgh', 'Abcdefg1', 'Abcdefg1!xyzXYZ' | Too short / Weak / Good / Strong | FW UI-F2, PW UI-F2 |
| UI-F3 | register | 390 | tap show password | input type text, tooltip "Hide password" | FW UI-F3, PW UI-F3 |
| UI-F4 | register | 390 | email "not-an-email" | rejected client-side, no request | FW UI-F4, PW UI-F4 (known bug) |
| UI-F5 | register | 390 | phone "abc12" | rejected with visible message | PW UI-F5 |
| UI-F6 | login | 390 | wrong credentials | error banner, button usable | PW UI-F6 |
| UI-F7 | register | 390 | double-click Create Account | exactly one request | PW UI-F7 (known bug) |
| UI-F8 | register | 390 | reuse an email | server error shown inline | PW UI-F8 |
| UI-F9 | register | 360/390 | 300 chars, unicode, emoji, RTL in name | no overflow/exception | FW UI-F9, PW UI-F9 |
| UI-F10 | login | 390 | paste into email | accepted | PW UI-F10 |
| UI-F11 | OTP | 390 | Send OTP | dev OTP card with the code | PW UI-F11 |
| UI-F12 | OTP | 390 | wrong code, then correct code | error, then Home | PW UI-F12 |
| UI-F13 | forgot | 390 | unknown account | neutral outcome, no exception | PW UI-F13 |
| UI-F14 | forgot | 390 | request reset token | token + new-password step shown | PW UI-F14 |
| UI-F15 | profile | 390 | Edit, rename, Save | dialog closes, name shown | PW UI-F15 |
| UI-F16 | profile | 390 | Cancel / Escape | closes without saving | PW UI-F16, FW UI-F16 |
| UI-F17 | login | 390 | API unreachable (route abort) | error, button re-enabled | PW UI-F17 |
| UI-F18 | all | 390 | open every screen | no stuck spinner | PW UI-F18 |

## 5. Visual regression

| ID | Screen | Viewport | Steps | Expected | Automated |
|----|--------|----------|-------|----------|-----------|
| UI-V1 | onboarding, register, login, OTP, forgot, home, transactions, budget plan, add expense, groups, profile | 390, 1024 | pump page | matches golden (Ahem font) | GD `golden_test.dart` (22 images) |
| UI-V2 | all 14 authenticated screens | 390, 1024 | screenshot of release build | non-blank; kept in scratchpad, not committed | PW `console-perf-visual.spec.js` UI-V1 |
| UI-V3 | theme | n/a | light/dark | app is dark-only today (FE-024); add light goldens with the theme branch | M / future |

## 6. Cross-browser

UI-X1: run all PW specs on chrome, msedge, chromium, firefox, webkit; differences listed in `docs/UI_TEST_REPORT.md`.

## 7. Performance smoke

| ID | Screen | Steps | Expected | Automated |
|----|--------|-------|----------|-----------|
| UI-P1 | first load, release build | cold load, time until "Next" is actionable; transferred bytes | < 8 s on localhost, < 12 MB | PW `console-perf-visual.spec.js` UI-P1 |
| UI-P2 | Home, Transactions | wheel-scroll up/down, rAF frame times | p95 < 100 ms | PW UI-P2 |

## 8. Console hygiene

| ID | Screen | Steps | Expected | Automated |
|----|--------|-------|----------|-----------|
| UI-C1 | all public + authenticated screens | visit each, record console/network | zero uncaught exceptions, console errors, failed requests; no unexpected 4xx/5xx | PW UI-C1 (per-screen counts attached) |
| UI-C2 | dialogs, FAB, nav taps | interact | no exceptions | PW UI-C2 |

## 9. Planned (not yet buildable)

OTP resend countdown (429 + Retry-After), light/dark theme + toggle (both themes, persistence, no flash on reload, AA
contrast of every role pair for both themes, dark pixels unchanged vs the goldens above), ₹ formatter / time-based
greeting / relative dates (FE-021), loading/empty/error states (FE-020), Add Expense form (FE-019). Cases are added when
the frontend branch delivers them.
