# Spenticals Bug Tracker

Reporting rules: the **Backend Tester** reports backend bugs only (section A), the **UI Tester** reports UI/frontend bugs only (section B), and either may report integration bugs (section C) when free. The respective developer (Senior Dev = backend, Senior Frontend Dev = frontend) fixes; the reporting tester re-verifies; the CTO reviews and merges. Testers never fix production code.

Severity: Critical · High · Medium · Low · Info. Status: Open · In progress · Fixed (merged) P0 hardening 6634f8b · Fixed (merged) · Accepted · Won't fix · Planned · Deferred (<target>).
P0 closure program (2026-10-13): see `docs/p0-closure/CTO_DECISIONS.md`. New IDs: Backend Tester BE-040..069, UI Tester FE-040..069, integration INT-010..029. Append rows at the end of a section; edit only your own rows' status.
Seeded 2026-10-13 from all reports so far (counts approximate). P0 closed 2026-10-13: everything fixed on `feature/p0-hardening` @ c0e641d is merged into `v_0.0.1` (merge commit 6634f8b).

## A. Backend

| ID | Sev | Description | Found by | Owner | Status |
|----|-----|-------------|----------|-------|--------|
| BE-001 | Critical | OTP returned in the API response (account takeover) | Review | Sr Dev | Fixed (merged) 0.1 |
| BE-002 | Critical | Password reset token returned in the API response | Review | Sr Dev | Fixed (merged) 0.1 |
| BE-003 | High | OTP guesses unlimited | Review | Sr Dev | Fixed (merged) 0.1 |
| BE-004 | Medium | "Forgot password" and `/login` reveal which accounts exist | Review/CTO | Sr Dev | Fixed (merged) 0.1 |
| BE-005 | Medium | Hard-coded fallback JWT secret and DB password | Review | Sr Dev | Fixed (merged) 0.2 |
| BE-006 | Medium | Missing `CORS_ALLOWED_ORIGINS`/`JWT_SECRET` silently accepted; misleading error; in-code default secret (3 bugs) | Tester | CTO fixed | Fixed (merged) 0.2 |
| BE-007 | High | No DB migrations (schema built by hand) | Review | Sr Dev | Fixed (merged) 0.3 |
| BE-008 | Medium | OTPs and login sessions lost on restart (in-memory) | Review | Sr Dev | Fixed (merged) 0.5 |
| BE-009 | Medium | `mvn test` crashed the forked JVM (Surefire 3.5.5 bug); pinned 3.5.4 | Review | Sr Dev | Fixed (merged) 0.6 |
| BE-010 | High | OTP attempt limit bypassed by concurrent guesses | Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-011 | High | One correct OTP usable many times concurrently | Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-012 | High | Expired/invalid/missing token returned 403 empty body, so app refresh never fired | UI Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-013 | Medium | Non-security errors (404/405/400/415/500) all returned 401 | Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-014 | Medium | Password reset did not revoke existing refresh sessions | Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-015 | Low | Raw emails and plaintext OTP digits stored in Redis values | Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-016 | Low | Forgot-password timing differed (2 s vs 0.01 s) during a Redis outage | Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-017 | Low | A burst of identical correct OTP requests could burn a valid code | Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-018 | Low | Resend racing with wrong guesses could delete the fresh OTP | Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-019 | Low | Deleted user's refresh token returned 404 | Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-020 | Low | Health probes returned 403; health DOWN in memory mode | Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-021 | Low | `PUT /users/me` accepted an empty name | UI Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-022 | Low | `/error` returned a non-ApiResponse shape | Tester | Sr Dev | Fixed (merged) P0 hardening 6634f8b |
| BE-023 | Low | Refresh-store Lua scripts only tested against a fake Redis | Tester | Sr Dev | In progress (P0 closure: Dev commits real-Redis tests; closed with BE-024) |
| BE-024 | Low | Wrong-type Redis index key leaves a stray token key; reset/logout 500 | Tester | Sr Dev | In progress (P0 closure: fix per CTO_DECISIONS c - compensating token restore, token+index in one script, 503 not 500) |
| BE-025 | Info | Revoke script not Redis-Cluster-safe (fine for one Redis) — document | Tester | Sr Dev | Accepted (document in LOCAL_SETUP.md, wording in CTO_DECISIONS b) |
| BE-026 | Info | Names made only of Unicode spaces accepted | Tester | Sr Dev | In progress (P0 closure: Unicode-aware name rule per CTO_DECISIONS c) |
| BE-027 | Info | `/api/v1/%zz` returns Tomcat's HTML 400 | Tester | — | Won't fix (documented; wording in CTO_DECISIONS b) |
| BE-028 | Info | Login that verified the password before a reset can still create a session; access JWT valid up to 15 min after reset | Tester | — | Accepted (document in LOCAL_SETUP.md, wording in CTO_DECISIONS b) |
| BE-029 | Info | No per-destination OTP resend cooldown | Tester | Sr Dev (CTO decided) | In progress (P0 closure: 30 s per-destination cooldown, 429 + Retry-After; CTO_DECISIONS a). OWNER DECISION PENDING (default: 30 s, configurable) |
| BE-030 | Info | Flyway warns PostgreSQL 18 is newer than tested | Tester | — | Accepted (document in LOCAL_SETUP.md, wording in CTO_DECISIONS b) |
| BE-031 | Planned | `transactions` table must become the single Expense table (type INCOME/EXPENSE) | Owner | Sr Dev | Deferred (module 5; owner sign-off 2026-10-13) |
| BE-040 | High | Banned/inactive account keeps minting tokens: `AuthServiceImpl.refreshToken()` never checks `UserStatus`. Repro: register, set `users.status=BANNED`, `POST /auth/refresh-token` with its refresh token -> 200 + new tokens (password login is refused). Test: `LoginE2ETest` LI-API-26 (enabled) | Auth Tester | Sr Dev | Fixed on feature/p0-close-backend b25f6b2; re-verified by Auth Tester (merge pending) |
| BE-041 | High | `POST /auth/otp/verify` issues access+refresh tokens for a BANNED/INACTIVE account (password login for it is refused). Repro: set status BANNED, `otp/send`, `otp/verify` -> 200 with `tokens`. Test: `LoginE2ETest` LI-API-22 (enabled) | Auth Tester | Sr Dev | Fixed on feature/p0-close-backend b25f6b2; re-verified by Auth Tester (merge pending) |
| BE-042 | Medium | No login throttling/lockout: `spenticals.security.rate-limiter.*` is configured but nothing implements it; 200 consecutive wrong passwords all answer 401 and the right password still works. Test: `LoginE2ETest` LI-API-15 (enabled) | Auth Tester | Sr Dev | Fixed on feature/p0-close-backend b25f6b2; re-verified by Auth Tester (merge pending) |
| BE-043 | Medium | Register with a 73-100 character password (allowed by `@Size(max=100)`) returns 500: BCrypt rejects more than 72 bytes. Repro: `POST /auth/register` with a 100-char password. Test: `LoginE2ETest` LI-API-10c (enabled) | Auth Tester | Sr Dev | Fixed on feature/p0-close-backend b25f6b2; re-verified by Auth Tester (merge pending) |
| BE-044 | Low | NUL character in the login username (`ab`) makes PostgreSQL fail (`invalid byte sequence 0x00`) and the API answers 500 instead of the generic 401. Test: `LoginE2ETest` LI-API-11b (enabled) | Auth Tester | Sr Dev | Fixed on feature/p0-close-backend b25f6b2; re-verified by Auth Tester (merge pending) |
| BE-045 | Info | Policy question: the access token of an account banned afterwards stays valid on `/users/me` until it expires (stateless JWT, status not re-checked). Test `LoginE2ETest` LI-API-27 records the current status | Auth Tester | CTO | Fixed on feature/p0-close-backend b25f6b2; re-verified by Auth Tester (merge pending) |
| BE-046 | Low | Phone DTO `@Size(max=20)` runs on the RAW text before `PhoneRules` strips separators, so a valid number typed with many separators (> 20 characters, e.g. `  +91 (853) 997-5240 `) is 400 "phone size must be between 0 and 20" instead of 201/409. Test: `PhoneE2ETest` PH-API-13 (enabled) | Auth Tester | Sr Dev | Fixed on feature/p0-close-backend 1d081f4; re-verified by Auth Tester (merge pending) |

## B. Frontend / UI

| ID | Sev | Description | Found by | Owner | Status |
|----|-----|-------------|----------|-------|--------|
| FE-001 | High | No route guards, session restore or token refresh | Review | Sr FE Dev | Fixed (merged) 0.8 |
| FE-002 | Medium | Failed logout left tokens; failed login broke other pages; rebuild crash; fragile JSON | Review | Sr FE Dev | Fixed (merged) 0.8 |
| FE-003 | Medium | Passwords/tokens logged; Android emulator API address wrong | Review | Sr FE Dev | Fixed (merged) 0.8 |
| FE-004 | Medium | 5xx on refresh forced logout; form bodies logged unredacted | Tester | Sr FE Dev | Fixed (merged) 0.8 |
| FE-005 | Low | Flutter widget test failed (no ProviderScope) | Review | Sr FE Dev | Fixed (merged) 0.6 |
| FE-006 | Low | PII in logs; network logs possible in release builds | UI Tester | Sr FE Dev | Fixed (merged) P0 hardening 6634f8b |
| FE-007 | Low | Profile nav item overlapped by the `+` button | UI Tester | Sr FE Dev | Fixed (merged) P0 hardening 6634f8b |
| FE-008 | Low | Missing field labels; `+` announced twice; back arrow unlabeled | UI Tester | Sr FE Dev | Fixed (merged) P0 hardening 6634f8b |
| FE-009 | Low | Edit-profile dialog threw "controller used after dispose" on save | UI Tester | Sr FE Dev | Fixed (merged) P0 hardening 6634f8b |
| FE-010 | Low | Home greeting hard-coded "Rahul Sharma" | UI Tester | Sr FE Dev | Fixed (merged) P0 hardening 6634f8b |
| FE-011 | Low | After reset/Log In the user landed on Create account; login mode lost on reload | UI Tester | Sr FE Dev | Fixed (merged) P0 hardening 6634f8b |
| FE-012 | Low | Backend offline at startup showed Create account with no message | UI Tester | Sr FE Dev | Fixed (merged) P0 hardening 6634f8b |
| FE-013 | Medium | Transactions `+` button does nothing | UI Tester | Sr FE Dev | In progress (P0 closure; per CTO_DECISIONS g scope) |
| FE-014 | Low | Blank name in profile dialog fails only on server (raw message, input lost) | UI Tester | Sr FE Dev | In progress (P0 closure) |
| FE-015 | Low | Register mode toggle doesn't update the URL | UI Tester | Sr FE Dev | In progress (P0 closure) |
| FE-016 | Low | Offline Retry on a deep link lands on Home | UI Tester | Sr FE Dev | In progress (P0 closure) |
| FE-017 | Medium | All non-auth pages are static mock data (no repositories/providers) | Review | Sr FE Dev | Deferred (per module 1-15; owner sign-off 2026-10-13) |
| FE-018 | Medium | Dead controls on many pages (no-op `onPressed`) | Review | Sr FE Dev | In progress (P0 closure; per CTO_DECISIONS g scope) |
| FE-019 | Medium | Add Expense is a static page: no form, validation or submit | Review | Sr FE Dev | In progress (P0 closure; per CTO_DECISIONS g scope) |
| FE-020 | Medium | No loading/empty/error states outside auth | Review | Sr FE Dev | In progress (P0 closure; auth/profile pages; rest per module) |
| FE-021 | Low | Hard-coded "Good morning", "Rs" amounts, May 2026 dates | Review | Sr FE Dev | In progress (P0 closure: time-based greeting, formatInr with Indian grouping, no 'Rs'; CTO_DECISIONS e) |
| FE-022 | Low | Three page layouts; no max width on wide screens | Review | Sr FE Dev | In progress (P0 closure) |
| FE-023 | Low | Few accessibility labels; touch targets/contrast unchecked outside auth | Review | Sr FE Dev | In progress (P0 closure) |
| FE-024 | Low | No light theme or toggle (owner wants one) | Owner | Sr FE Dev + Designer | In progress (P0 closure: design flow UX-THEME-1..13, THEME_DESIGN_DECISIONS.md) |
| FE-025 | Info | `buildLightTheme()` is a misnamed alias of the dark theme | Review | Sr FE Dev | In progress (P0 closure: real dark/light builders, alias removed; THEME_DESIGN_DECISIONS.md) |
| FE-026 | Info | FRONTEND_ARCHITECTURE.md is stale | Review | Sr FE Dev | In progress (P0 closure) |
| FE-027 | Info | App never run on a phone/emulator | Review | UI Tester | Deferred (owner-side device test; owner sign-off 2026-10-13) |
| FE-028 | Info | `flutter pub get` exits non-zero on Windows (Developer Mode off) | Review | Owner | Deferred (owner-side environment; owner sign-off 2026-10-13) |
| FE-029 | Info | First launch: `/register` opens without onboarding | UI Tester | CTO | Accepted (documented in FRONTEND_ARCHITECTURE.md: direct /register intentionally skips onboarding) |
| FE-040 | Medium | Onboarding overflows horizontally (RenderFlex 62 px at 360, 102 px at 320, also landscape): BmButton label Row (bm_button.dart:46) is not flexible. Repro: flutter test test/ui/layout_matrix_test.dart (keys layout:/@320..390, layout:/@844x390) | UI Tester | Sr FE Dev | Open |
| FE-041 | Medium | Sync status and Notifications overflow on phones <= 430 px (half-width BmButtons, same Row). Repro: layout_matrix_test.dart layout:/sync-status, layout:/notifications | UI Tester | Sr FE Dev | Open |
| FE-042 | Medium | Dead ends: Sync status, Notifications, Investments, Loans, Groups (no bottom nav), Categories, Reports, Export, Icon manager have no working back/home control; OTP has no way back; none of the 8 feature pages is reachable from any control (only deep link). Repro: e2e-ui navigation UI-N5/N9/N10; navigation_forms_test UI-N9 | UI Tester | Sr FE Dev | Open |
| FE-043 | Low | Profile overflows in landscape 844x390. Repro: layout_matrix_test.dart layout:/profile@844x390 | UI Tester | Sr FE Dev | Open |
| FE-044 | Low | Overflow at 1.3x system text scale on Onboarding, Forgot password (360), Budget plan, Sync status, Notifications, Icon manager. Repro: layout_matrix_test.dart UI-T1 scale 1.3 | UI Tester | Sr FE Dev | Open |
| FE-045 | Medium | At 2.0x text scale nearly every screen overflows and primary labels are clipped (Create Account label right edge 428 px on a 360 px screen). Fix BmButton (Flexible text, wrap/ellipsis, min height not fixed). Repro: UI-T1 scale 2.0, UI-T2 | UI Tester | Sr FE Dev | Open |
| FE-046 | Medium | Bottom-nav items are 38-50 x 39 px (< 44 px), InkWell without button/selected semantics. Repro: semantics_test UI-A3 /home; e2e-ui UI-A3 | UI Tester | Sr FE Dev | Open |
| FE-047 | Medium | Tappable controls without accessible name: Add expense close (X), Budget plan back arrow, 4 Export switches (axe: aria-command-name, aria-toggle-field-name). Repro: semantics_test UI-A2, e2e-ui UI-A1/A2 | UI Tester | Sr FE Dev | Open |
| FE-048 | Low | No client-side email validation on Register (invalid email goes to the server). Repro: UI-F4 | UI Tester | Sr FE Dev | Open |
| FE-049 | Low | textTertiary (45% white) contrast 4.48:1 on surface, 4.33:1 on surfaceHigh (inactive nav label 10 px), 4.07:1 as hint on field fill (AA needs 4.5). Repro: contrast_test.dart c12-c14 | UI Tester | Sr FE Dev | Open |
| FE-050 | Medium | Brand #6C2EFA on surfaceHigh #251840 is 2.66:1 (active nav icon + 10 px label; needs 4.5 text / 3 icon); focus border on surface 2.94:1. Repro: contrast_test.dart c15-c17 | UI Tester | Sr FE Dev | Open |
| FE-051 | Low | Text-field border (12% white) 1.40:1 against surface (needs 3:1 for component boundary). Repro: contrast_test.dart c18 | UI Tester | Sr FE Dev | Open |
| FE-052 | Medium | Double-click on Create Account sends two register requests (button not disabled until rebuild). Repro: e2e-ui UI-F7 | UI Tester | Sr FE Dev | Open |
| FE-053 | Low | Each text field renders two inputs (a disabled one named by the label and the real one named by its hint); autocomplete is off on name, phone and password inputs (only email has a token); no new-password/current-password/one-time-code hints for password managers. Repro: e2e-ui UI-A4, UI-A6 | UI Tester | Sr FE Dev | Open |
| FE-054 | Medium | Form error banner is not a live region / alert: screen readers are not told when submit fails. Repro: e2e-ui UI-A5 | UI Tester | Sr FE Dev | Open |
| FE-055 | Low | Logo image has no alt text (axe role-img-alt, serious) on onboarding/register. Repro: e2e-ui UI-A1 | UI Tester | Sr FE Dev | Open |
| FE-056 | Medium | Enter in the password field does not submit login/register (no textInputAction/onSubmitted). Repro: e2e-ui UI-A8 | UI Tester | Sr FE Dev | Open |
| FE-057 | Low | No client-side phone validation (letters accepted); see INT-010. Repro: e2e-ui UI-F5 | UI Tester | Sr FE Dev | Open |
| FE-058 | Info | Web build fetches Roboto from fonts.gstatic.com at runtime (third-party request, fails offline); bundle the font. Repro: e2e-ui UI-P1 transfer list | UI Tester | Sr FE Dev | Open |
| FE-059 | Info | Desktop-density web: text buttons are 32 px high in desktop browsers (Material density); touch builds are fine (48 px in widget tests). Repro: e2e-ui UI-A3 list | UI Tester | Sr FE Dev | Open |
| FE-060 | Low | Tab on Register visits the name/phone fields twice and skips the email and password inputs (first seen on Edge, reproduces intermittently on Chrome). Repro: npx playwright test --project=msedge -g UI-A7 (spec fixme on msedge) | UI Tester | Sr FE Dev | Open |
| FE-061 | Medium | Pushed pages Notifications and Sync status have no visible back control (only browser/system back). Repro: Home bell -> Notifications, or Profile -> Sync status; e2e-ui UI-N9 | UI Tester | Sr FE Dev | Open |
| FE-062 | Low | Touch-size build: Sync status "Keep mine"/"Use server" are 23-27 px high and "Save Category" 41 px (< 44). Repro: semantics_test UI-A3 /sync-status, /categories | UI Tester | Sr FE Dev | Open |
| FE-063 | Medium | OTP page: the real code input has no accessible name and no autocomplete=one-time-code (axe "label" critical); the six digit boxes are display-only. Repro: e2e-ui UI-A1 on /otp; semantics_test UI-A2 /otp | UI Tester | Sr FE Dev | Open |
| FE-064 | Low | Login lockout countdown starts at 15:00 for Retry-After 891 s (UX-THEME-4: mm:ss from Retry-After, e.g. 14:32). Repro: 10 wrong logins then the 11th, compare header and button | UI Tester | Sr FE Dev | Open |
| FE-065 | High | Appearance choice not saved on the web build: environment, not an app bug. The tester's tree had a stale `.dart_tool/flutter_build/<hash>/web_plugin_registrant.dart` (no SharedPreferencesPlugin) because `flutter pub get` fails without Windows Developer Mode (FE-028); VERIFIED FIXED after a clean build (key flutter.spenticals.themeMode written, no alert, survives reload, no theme flash) | UI Tester | Sr FE Dev | Closed (environment, see FE-028) |
| FE-066 | Medium | Appearance sheet keeps its dark container when switching to Light: title and caption (dark text) are illegible on the dark sheet while the page behind turns light. Repro: system dark, Profile > Appearance > Light, screenshot ex10-light.png | UI Tester | Sr FE Dev | Open |
| FE-067 | Low | Lockout banner deviates from UX-THEME-4: single bold amber line instead of title ("Too many failed login attempts.") + body ("Try again in N minutes.") | UI Tester | Sr FE Dev | Open |
| FE-068 | Low | Appearance sheet deviates from UX-THEME-2: no drag handle; radio ring on the left and preview on the right (design: preview left, check circle right on the selected row) | UI Tester | Sr FE Dev | Open |
| FE-069 | Low | Inline phone error "Enter a valid phone number, for example +919876543210." is truncated with an ellipsis at 390 px instead of wrapping | UI Tester | Sr FE Dev | Open |
| FE-070 | Low | Home scrollable region is not keyboard focusable (axe scrollable-region-focusable, serious) | UI Tester | Sr FE Dev | Open |
| FE-071 | Low | UX-THEME-4 copy: wrong-credentials banner reads "Invalid username or password" (design: "Invalid email, phone or password."). Frame ux4-dark/light; screenshot conf-ux4-login-error-dark-390.png | UI Tester | Sr FE Dev | Open |
| FE-072 | Low | UX-THEME-5 OTP page deviates: header is a back circle + shield (design: Spenticals logo + shield); code label "One-time code" (design "Enter the 6-digit code"); no neutral success line "If the account exists, a code was sent. Enter it above."; "OTP expires in 10 minutes" (design 5); no "Back to login" link; resend countdown without timer icon. Frame ux5-dark; screenshot conf-ux5-otp-dark-390.png, ex12-a.png | UI Tester | Sr FE Dev | Open |
| FE-073 | Low | UX-THEME-5/6 back control is a filled tonal circle; design shows a plain 48 px arrow. Screenshots conf-ux6-forgot-dark-390.png | UI Tester | Sr FE Dev | Open |
| FE-074 | Low | UX-THEME-12 Edit profile dialog uses outlined Material fields with notched floating label; design uses filled fields with inset label and a focus ring; phone shown raw (+919597481505) instead of "+91 98765 43210". Screenshot conf-ux12-edit-profile-dark-390.png | UI Tester | Sr FE Dev | Open |
| FE-075 | Low | UX-THEME-11 Profile copy/icon: row title "Notification preferences" (design "Notifications"); Biometric row icon is a fingerprint on a green tile (design shield-check). Screenshot conf-ux11-profile-light-390.png | UI Tester | Sr FE Dev | Open |
| FE-076 | Medium | Forgot password step 2 (Token): the real token input has no accessible name (aria-label empty; the visible "Reset token" label sits on a separate disabled input). Same two-input pattern as FE-053. Repro: send reset token, inspect `input:not([disabled])` on step 2 | UI Tester | Sr FE Dev | Open |
| FE-077 | Low | OTP page exposes an extra unnamed tappable 350x48 node on top of the named "Verification code" field (duplicate control). Repro: semantics_test UI-A2 /otp | UI Tester | Sr FE Dev | Open |
| FE-078 | Low | Budget plan: browser Back from the Review step leaves the Plans tab (goes to previous page) instead of returning to the Allocate step (CTO_DECISION_BUDGET_PLAN_NAV). PopScope exists; web history navigation bypasses it. Android system back not tested. Repro: Plans > Continue to Review > browser Back | UI Tester | Sr FE Dev | Open |
| FE-079 | Low | OTP page after Send: no neutral success line "If the account exists, a code was sent. Enter it above." (UX-THEME-5); expiry copy says 10 minutes (design 5, matches server TTL: design text should be updated) | UI Tester | Sr FE Dev | Open |
| FE-080 | Low | Categories (UX-THEME-13) has no back control (design: arrow at top-left); the page is a dead end except via browser back. Screenshot conf-ux13-categories-dark-390.png | UI Tester | Sr FE Dev | Open |
| FE-081 | Low | Transactions (UX-THEME-8) filter chips: build shows All/Expense/Income/More filters, design shows All/Expense/Income/Dining/October. Screenshot conf-ux8-transactions-dark-390.png | UI Tester | Sr FE Dev | Open |

## C. Integration / Process

| ID | Sev | Description | Found by | Owner | Status |
|----|-----|-------------|----------|-------|--------|
| INT-001 | Low | Tracker said 82 tasks vs 86; design docs say "BudgetPro", code says "Spenticals" | Review | CTO | Resolved by CTO: Spenticals canonical; resources/README.md added, design assets left historical; xlsx is the master task list (86); fixed in P0 closure docs |
| INT-002 | Info | Docker Desktop not on PATH; native Postgres holds 5432 (compose uses 5433) | Tester | Sr Dev | Fixed (docs, merged) P0 hardening 6634f8b |
| INT-003 | — | Findings from the UI Tester and the login/logout Tester (stopped before delivering) not yet in this tracker | — | UI Tester | In progress (UI Tester and login/logout Tester deliver findings via branches test/ui and test/login-logout; merge order in CTO_DECISIONS h) |
| INT-004 | Info | CTO closure review: `devResetToken` is returned only for existing active accounts when `EXPOSE_DEV_CODES=true` (local default), so account existence is observable in the local profile only; documented in LOCAL_SETUP.md, off everywhere else | CTO | Sr Dev | Accepted (documented) |
| INT-005 | Low | CTO closure review: no CI pipeline yet; CI must set `SPENTICALS_TEST_REQUIRE_PG=true` and `SPENTICALS_TEST_PG_URL` so DB tests cannot be silently skipped (module 17) | CTO | Sr Dev | Deferred (module 17; owner sign-off 2026-10-13) |
| INT-010 | Medium | Backend accepts any phone string at register ("abc12", 20 digits); no format validation. Found by UI Tester via e2e-ui UI-F5 | UI Tester | Sr Dev | Open |
| INT-011 | Medium | Register with an already-used phone returns 500 "Unexpected error" (uq_users_phone violation) instead of 409 with a message; UI shows the generic error. Repro: POST /api/v1/auth/register twice with the same phone | UI Tester | Sr Dev | Open |
