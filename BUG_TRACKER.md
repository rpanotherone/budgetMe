# BudgetMe Bug Tracker

Reporting rules: the **Backend Tester** reports backend bugs only (section A), the **UI Tester** reports UI/frontend bugs only (section B), and either may report integration bugs (section C) when free. The respective developer (Senior Dev = backend, Senior Frontend Dev = frontend) fixes; the reporting tester re-verifies; the CTO reviews and merges. Testers never fix production code.

Severity: Critical · High · Medium · Low · Info. Status: Open · In progress · Fixed (merged) P0 hardening 6634f8b · Fixed (merged) · Accepted · Won't fix · Planned.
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
| BE-023 | Low | Refresh-store Lua scripts only tested against a fake Redis | Tester | Sr Dev | Open (work uncommitted) |
| BE-024 | Low | Wrong-type Redis index key leaves a stray token key; reset/logout 500 | Tester | Sr Dev | Open |
| BE-025 | Info | Revoke script not Redis-Cluster-safe (fine for one Redis) — document | Tester | Sr Dev | Open |
| BE-026 | Info | Names made only of Unicode spaces accepted | Tester | Sr Dev | Open |
| BE-027 | Info | `/api/v1/%zz` returns Tomcat's HTML 400 | Tester | — | Won't fix (documented) |
| BE-028 | Info | Login that verified the password before a reset can still create a session; access JWT valid up to 15 min after reset | Tester | — | Accepted (document) |
| BE-029 | Info | No per-destination OTP resend cooldown | Tester | CTO | Open (CTO decision) |
| BE-030 | Info | Flyway warns PostgreSQL 18 is newer than tested | Tester | — | Accepted |
| BE-031 | Planned | `transactions` table must become the single Expense table (type INCOME/EXPENSE) | Owner | Sr Dev | Planned (module 5) |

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
| FE-013 | Medium | Transactions `+` button does nothing | UI Tester | Sr FE Dev | Open (work uncommitted) |
| FE-014 | Low | Blank name in profile dialog fails only on server (raw message, input lost) | UI Tester | Sr FE Dev | Open |
| FE-015 | Low | Register mode toggle doesn't update the URL | UI Tester | Sr FE Dev | Open |
| FE-016 | Low | Offline Retry on a deep link lands on Home | UI Tester | Sr FE Dev | Open |
| FE-017 | Medium | All non-auth pages are static mock data (no repositories/providers) | Review | Sr FE Dev | Open (per module) |
| FE-018 | Medium | Dead controls on many pages (no-op `onPressed`) | Review | Sr FE Dev | Open (work uncommitted) |
| FE-019 | Medium | Add Expense is a static page: no form, validation or submit | Review | Sr FE Dev | Open (work uncommitted) |
| FE-020 | Medium | No loading/empty/error states outside auth | Review | Sr FE Dev | Open (work uncommitted) |
| FE-021 | Low | Hard-coded "Good morning", "Rs" amounts, May 2026 dates | Review | Sr FE Dev | Open (owner: ₹ formatter) |
| FE-022 | Low | Three page layouts; no max width on wide screens | Review | Sr FE Dev | Open |
| FE-023 | Low | Few accessibility labels; touch targets/contrast unchecked outside auth | Review | Sr FE Dev | Open |
| FE-024 | Low | No light theme or toggle (owner wants one) | Owner | Sr FE Dev + Designer | Open |
| FE-025 | Info | `buildLightTheme()` is a misnamed alias of the dark theme | Review | Sr FE Dev | Open |
| FE-026 | Info | FRONTEND_ARCHITECTURE.md is stale | Review | Sr FE Dev | Open |
| FE-027 | Info | App never run on a phone/emulator | Review | UI Tester | Open (environment) |
| FE-028 | Info | `flutter pub get` exits non-zero on Windows (Developer Mode off) | Review | Owner | Open (environment) |
| FE-029 | Info | First launch: `/register` opens without onboarding | UI Tester | CTO | Accepted (document) |

## C. Integration / Process

| ID | Sev | Description | Found by | Owner | Status |
|----|-----|-------------|----------|-------|--------|
| INT-001 | Low | Tracker said 82 tasks vs 86; design docs say "BudgetPro", code says "BudgetMe" | Review | CTO | Open |
| INT-002 | Info | Docker Desktop not on PATH; native Postgres holds 5432 (compose uses 5433) | Tester | Sr Dev | Fixed (docs, merged) P0 hardening 6634f8b |
| INT-003 | — | Findings from the UI Tester and the login/logout Tester (stopped before delivering) not yet in this tracker | — | UI Tester | Pending |
| INT-004 | Info | CTO closure review: `devResetToken` is returned only for existing active accounts when `EXPOSE_DEV_CODES=true` (local default), so account existence is observable in the local profile only; documented in LOCAL_SETUP.md, off everywhere else | CTO | Sr Dev | Accepted (documented) |
| INT-005 | Low | CTO closure review: no CI pipeline yet; CI must set `BUDGETME_TEST_REQUIRE_PG=true` and `BUDGETME_TEST_PG_URL` so DB tests cannot be silently skipped (module 17) | CTO | Sr Dev | Open |
