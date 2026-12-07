# UI design conformance (UX-THEME-1..13) and fix re-verification - FINAL PASS

Build under test: `test/ui` = `v_0.0.1` 45f9392 (frontend fixes J/K/L/M/N, Appearance diagnostics, backend) merged; RELEASE web build made after
`rm -rf frontend/.dart_tool/flutter_build` (clean plugin registrant), real backend jar built from the same tree (ports 8089/8099, in-memory
stores, scratch DB, default throttles). Chrome. Captured by `frontend/e2e-ui/specs/conformance.spec.js` (dark and light x 390 and 1024;
light/dark = OS colour scheme "System default") and compared with `design/theme/shots/ux<N>-<theme>.png`. Screenshots and montages
(design left, build right) are not committed: `...\scratchpad\ui\conf\conf-<ux>-<state>-<theme>-<width>.png` and
`...\scratchpad\ui\mont-ux<N>-<theme>.png` (scratchpad = C:\Users\rpano\AppData\Local\Temp\claude\d--allData-projects-BudjetMe\acaed9dc-5f74-47ac-a864-3caf70392aef\scratchpad).
Fonts differ (design frames: system sans; app: Roboto) and are not counted.

## Per design

| UX-THEME | Page | Verdict | Deviations |
|----------|------|---------|-----------|
| 1 | Tokens / roles | MATCHES | `contrast_test.dart`: 21 role pairs x 2 themes pass AA. |
| 2 | Appearance toggle | MATCHES | Row after Language, sheet with handle, preview left + radio right, System/Light/Dark, instant apply, stays open, correct light surfaces after switching (FE-066 fixed), persistence works after a clean build (FE-065), no wrong-theme flash on reload (body background only the saved colour from the first frame). Selected indicator is a radio dot (design: filled check circle) - cosmetic, not logged. "Light theme applied" announcement not observable without a screen reader. |
| 3 | Onboarding | MATCHES | slides 1-2 dark + light. |
| 4 | Register / login / lockout | MATCHES | Real backend: 10 wrong logins -> 11th = 429 `Retry-After: 891`; banner title + body, button "Try again in 14:51" (counts from the real header, CORS exposes it), typed values kept, copy "Invalid email, phone or password." (FE-064/067/071 fixed). |
| 5 | OTP | MATCHES (minor) | Logo + plain back, "Enter the 6-digit code", named "Verification code" input, "Back to login", resend countdown "Resend code in 0:29". Real cooldown: send twice -> 429 `Retry-After: 27` -> banner "Please wait 27 seconds before requesting another code" + disabled "Try again in 0:26". FE-079 (no neutral success line; expiry 10 min vs design 5) and FE-077 (extra unnamed tappable node). |
| 6 | Forgot / reset | MATCHES | Three steps (Identify -> Token + Continue -> New password + Reset Password) -> "Password updated"; plain back arrow. FE-076: step-2 token input has no accessible name. |
| 7 | Home | MATCHES (minor) | Header, summary, stats, insight, categories, FAB, bell -> Notifications, See all -> Plans/Transactions. Four tabs by CTO decision (design frame shows five). |
| 8 | Transactions | MATCHES (minor) | Summary cards, grouped row cards, FAB. FE-081 (chip set). |
| 9 | Add expense | MATCHES | Type toggle, amount card, category chips, description, date/plan selects, Receipt/Recurring, Save; saves and returns to Home (UI-only). |
| 10 | Budget plan | MATCHES | Steps indicator, unallocated banner, allocation rows, allocation sheet (amount + 75/80/90 thresholds + Save), Review step with "Save Plan" / "Back to allocation", nav on every step. FE-078: browser Back from Review leaves the tab. |
| 11 | Profile | MATCHES | "Notifications" row, Sync status row, Appearance row; header, stats, switch, Sign Out (FE-075 fixed). |
| 12 | Edit profile | MATCHES | Filled inset-label fields, formatted phone "+91 97082 91060", Escape/Cancel, inline "Enter your full name." (FE-074 fixed). |
| 13 | Categories | MATCHES (minor) | Segmented filter, grouped cards, Add category form (type, colour radios, icon, parent select, Save). FE-080: no back control. |

## Per bug id (FE-013..FE-081)

Legend: FIXED = VERIFIED FIXED in the browser/widget suite on this build; BROKEN = STILL BROKEN; n/a = not independently verifiable.

| ID | Verdict | Evidence / note |
|----|---------|-----------------|
| 013 | FIXED | Transactions + opens Add expense (pushed page), Close returns (UI-N8) |
| 014 | FIXED | blank name: inline "Enter your full name.", dialog stays |
| 015 | FIXED | `#/register?mode=login` on toggle |
| 016 | FIXED | offline at deep link -> Retry -> `/profile` |
| 017 | n/a | feature pages remain static mock data by design (per module) |
| 018 | FIXED | See all -> Plans/Transactions, FAB, bell, Sync row, pickers; the screenshot-diff sweep (UI-N11) is informational only |
| 019 | FIXED | real form, category chips, Save -> Home (persistence is backend work) |
| 020 | n/a | loading/empty/error states need failing data sources; not exercised |
| 021 | FIXED | rupee sign + Indian grouping, relative dates, current month (Nov 2026), time greeting |
| 022 | FIXED | 560 px column at 1440 |
| 023 | FIXED (with FE-053/054/060/070 open) | names, targets, contrast, axe: only FE-070 left |
| 025 | FIXED | real light theme / BmColors |
| 029 | n/a | accepted (documentation) |
| 040-045 | FIXED | layout_matrix: all 8 widths + landscape + 1.3x/2.0x pass (Investments 2.0x is a deferred page) |
| 046 | FIXED | nav items >= 44 px |
| 047 | FIXED | Close/back/export switches named |
| 048 | FIXED | "Enter a valid email address." inline |
| 049-051 | FIXED | contrast tests, both themes |
| 052 | FIXED | UI-F7: one register request on double click |
| 053 | BROKEN | `autocomplete=off` on name/phone/password inputs, OTP input has no one-time-code, two inputs per field |
| 054 | BROKEN (DOM) | error text not inside an aria-live/alert element (UI-A5 fixme) |
| 055 | FIXED | logo exposed as image "Spenticals" |
| 056 | FIXED | Enter submits login (UI-A8) |
| 057 | FIXED | copy "Enter a valid phone number, for example +919876543210." |
| 058 | BROKEN (Info) | still loads CanvasKit and Roboto from gstatic.com |
| 059 | n/a (Info) | desktop-density buttons 32 px; touch build measured by widget tests |
| 060 | BROKEN (intermittent) | Tab skips email/password, visits others twice (UI-A7 fixme) |
| 061 | FIXED | Back on Notifications and Sync status works |
| 062 | FIXED | touch-size widget test passes for in-view controls |
| 063 | FIXED | OTP input named "Verification code" (axe clean) |
| 064 | FIXED | countdown from real Retry-After (14:51 for 891 s) |
| 065 | FIXED (environment) | stale web plugin registrant on the tester's tree (FE-028); clean build: key `flutter.spenticals.themeMode` = light/dark/system, no alert, survives reload, no flash |
| 066 | FIXED | sheet light after switching from dark |
| 067 | FIXED | banner title + body |
| 068 | FIXED | handle, preview left, radio right (check-circle styling cosmetic) |
| 069 | FIXED | phone error wraps |
| 070 | BROKEN (Low) | Home scrollable region not keyboard focusable (axe, UI-A1 fixme) |
| 071 | FIXED | "Invalid email, phone or password." |
| 072 | FIXED (FE-079 left) | structure and copy match |
| 073 | FIXED | plain back arrow |
| 074 | FIXED | filled fields, formatted phone |
| 075 | FIXED | "Notifications" row |
| 076 | NEW, Medium | token input unnamed on Forgot step 2 |
| 077 | NEW, Low | unnamed tappable duplicate on OTP |
| 078 | NEW, Low | browser Back from Budget plan Review leaves the tab |
| 079 | NEW, Low | OTP: neutral success line missing |
| 080 | NEW, Low | Categories no back control |
| 081 | NEW, Low | Transactions filter chips differ from design |

No new High. New Medium: FE-076 (accessible name of the reset-token input).
