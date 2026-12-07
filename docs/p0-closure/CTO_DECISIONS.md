# P0 Closure - CTO Decisions (2026-10-13)

Scope: the owner wants every open P0 bug resolved and merged into `v_0.0.1` BEFORE P1 (Groups) starts. Five items cannot be fixed by a developer now and are deferred with sign-off (section g). The light theme + toggle (FE-024/FE-025) is INCLUDED and goes through the design flow (see THEME_DESIGN_DECISIONS.md, THEME_DESIGNER_BRIEF.md).

Legend: FIX = developer implements; ACCEPT = documented, no code; DEFER = target module recorded.

## a. BE-029 OTP resend cooldown - FIX (small, safe)

Decision: implement a per-destination resend cooldown on `POST /api/v1/auth/otp/send` now.

Why: OTP send is the one endpoint that will later cost money (SMS/WhatsApp, module 16) and can be used to spam a victim. The cost to add is one atomic counter that the store already supports (`VerificationCodeStore.increment`, fixed window). It does not reveal account existence: `otp/send` does not look up users (it accepts any destination), so a 429 is the same for every destination.

Design (exact):
- Config (`spenticals.security.*`, bound in `SpenticalsProperties`): `otp-resend-cooldown-seconds` = env `OTP_RESEND_COOLDOWN_SECONDS`, default **30**; `0` disables the cooldown (used by tests that send repeatedly). Validated >= 0 and <= OTP TTL at startup (fail with the property name).
- Key: same keyed-hash scheme as the OTP key (`otp-cd:` + hash of the normalized destination) in `RedisKeys`. No raw destination in Redis (BE-015 rule). TTL = cooldown seconds (the counter is the cooldown).
- Algorithm in `AuthServiceImpl.sendOtp`, BEFORE generating or storing a code: `long n = store.increment(cooldownKey, cooldown)`. `n == 1` -> proceed. `n > 1` -> throw `TooManyRequestsException(retryAfterSeconds)`. `increment` is atomic (Lua INCR + PEXPIRE only on creation), so concurrent bursts cannot all pass, and the TTL is not extended by repeated attempts: a hammering client is never locked out longer than the cooldown.
- Retry-After: add `Duration remainingTtl(String key)` to `VerificationCodeStore` (Redis `PTTL`; memory store from its expiry bookkeeping); ceil to whole seconds, minimum 1; if the TTL is unavailable (-1/-2) use the configured cooldown.
- Response: HTTP **429**, header `Retry-After: <seconds>`, body in the existing ApiResponse error shape: `success=false`, `message="Please wait N seconds before requesting another code"`, no data. Use whatever fields the current ApiResponse error shape has; do not invent new ones. New `TooManyRequestsException` mapped in `ApiExceptionHandler`. A send that fails because the store is down still returns 503.
- Existing "resend resets the counter" flow: UNCHANGED. An allowed resend replaces the OTP digest and therefore starts a fresh attempts counter (BE-018 design). The cooldown only limits how often a resend is allowed; a rejected (429) request leaves the current OTP valid and untouched.
- forgot-password is NOT put behind this cooldown now: it is enumeration-sensitive and returns a uniform 200; a 429 only for existing accounts would be an oracle, and for all accounts it is a behaviour change. Residual risk goes to module 17 (generic per-IP/per-destination rate limiter; `rate-limiter.*` properties already exist).
- Frontend: OTP page "Resend code" disabled with a visible countdown (default 30 s; on 429 use `Retry-After`); server message shown, never a raw error; countdown exposed to screen readers.
- Tests: first send 200; immediate second send 429 + `Retry-After` in [1, cooldown]; send after expiry 200 (memory fake clock / Redis with a 1 s cooldown); 20 concurrent sends -> exactly one 200; a 429 does not invalidate the pending OTP (verify still works); cooldown 0 disables; different destinations independent; case/whitespace variants of one destination share one cooldown; Redis key holds no raw destination; real-Redis test for Lua/TTL under the existing guard pattern; memory-store equivalent; existing tests that send twice set cooldown 0.

Rejected: (1) accept/defer - owner wants all bugs resolved and the fix is small; (2) timestamp stored inside the OTP value (non-atomic, mixes concerns); (3) silent 200 no-op (hides failure from the user); (4) longer default (60 s+): 30 s is conventional and configurable.
OWNER DECISION PENDING (default: 30 s, configurable): the user-visible resend wait.

## b. BE-025 / BE-027 / BE-028 / BE-030 - ACCEPT and document (no code)

Where: `backend/LOCAL_SETUP.md`, section "Known limitations" (add or extend), plus BUG_TRACKER.md status. Exact wording:

- BE-025: "Token revocation uses a Lua script that touches two keys (the token key and the per-user index). This is atomic on a single Redis (the supported topology). It is NOT Redis-Cluster-safe, because the keys can hash to different slots. If clustering is ever needed, the keys must share a hash tag (for example `{userId}`) and this script must be revisited (module 17)." Status: Accepted (documented).
- BE-027: "A malformed percent-encoding in the URL path (for example `/api/v1/%zz`) is rejected by the embedded Tomcat before Spring sees it, so the 400 response is Tomcat's HTML page rather than the ApiResponse JSON. The app never sends such URLs." Status: Won't fix (documented), unchanged.
- BE-028: "Password reset revokes all refresh sessions, but (1) a login that had already verified the old password just before the reset can still complete and create a session, and (2) an access JWT issued before the reset stays valid until it expires (default 15 minutes, `JWT_ACCESS_TOKEN_TTL_MINUTES`). Accepted: access tokens are stateless by design. If instant invalidation is ever required, add a per-user `tokenVersion` claim checked by `JwtAuthenticationFilter`." Status: Accepted (documented).
- BE-030: "Flyway logs a warning when the database is newer than the PostgreSQL version it was tested with (the developer's native PG 18). The supported local version is PostgreSQL 16 (docker compose). The warning is harmless; upgrade Flyway when the target PG version moves." Status: Accepted (documented).

Rationale: each is an inherent property of the chosen design with a known cheap remedy that is not worth the complexity before a real need (cluster, forced logout).

## c. BE-026 and BE-024 - FIX (Dev direction)

BE-026 (names made only of Unicode spaces). Dev:
1. One shared helper (e.g. `common/text/NameRules.normalizeName(String)`): NFC-normalize, `strip()`; reject when the result is empty OR contains no code point that is a letter, digit, mark, symbol or punctuation (every code point is whitespace, `Character.isSpaceChar`, ISO control, or Unicode category Cf such as U+200B/U+200D/U+FEFF/U+2060). Do NOT restrict to ASCII: Devanagari, Tamil etc. must pass.
2. Apply in the service layer for `register` and `PUT /users/me` so both share it. Keep the existing 400 message and shape; keep the max-length check, measured in code points after normalization. Persist the normalized value.
3. Tests: U+00A0, U+2003, U+3000, U+200B, U+FEFF, mixed spaces + ZWSP -> 400 on both endpoints; "Rahul", "राहुल शर्मा", "O'Brien-Smith", "  Ann  " (stored trimmed) accepted; emoji-only accepted (symbol) and documented as allowed.

BE-024 (wrong-type Redis index key leaves a stray token key; reset/logout 500). Do NOT simply move reset-token consumption to the end: consume-first is what makes the token single-use under concurrency (BE-011). Required outcomes:
1. Reset order stays: atomic consume of the reset token, set password, revoke sessions. If the revoke (or password write) fails with a store error and no password was written, the Dev restores the token with its remaining TTL by a compensating `put` (best effort), and the request returns 503, not 500. A concurrent second request in that window may see "invalid token": accepted.
2. The refresh-token issue path must not leave a stray token key when the index update fails: write token + index in ONE Lua script (preferred; also helps BE-025) or delete the token key in the catch block.
3. Logout/revoke on a wrong-type index key returns 503 with the generic message, never 500; log once at ERROR with the key hash, not the raw key.
4. Tests (real Redis, existing guard): `SET idxKey x` where a set is expected, then assert refresh issue -> 503 and no token key remains; logout -> 503; reset -> 503 and the same reset token works after the index key is repaired. The Dev also commits the uncommitted batch-5 real-Redis tests, which closes BE-023.
Fallback only if outcome 1 proves infeasible: document BE-024 as Accepted (needs manual Redis key tampering) - outcomes 2 and 3 stay required.

## d. FE-029 first launch opens /register without onboarding - ACCEPT + document

Decision: accept. Onboarding belongs to the splash -> onboarding -> register flow. Someone who opens `/register` directly (shared link, web hash deep link) wants registration, not a tour; redirecting would break the deep-link behaviour the owner chose. Document in FRONTEND_ARCHITECTURE.md (router section): "Direct navigation to `/register` (and `/register?mode=login`) intentionally skips onboarding." Status: Accepted (documented). No code.

## e. FE-021 and FE-025

FE-021 (hard-coded content): FIX greeting and formatting, not the mock data.
- Greeting from device local time with an injectable clock: Morning 05:00-11:59, Afternoon 12:00-16:59, Evening 17:00-04:59.
- Money: one `formatInr` helper in `core/formatting/`, Indian grouping (1,23,456.00), symbol U+20B9, never "Rs"; negative as "-₹1,234". Tests: 0, 999, 1000, 99999, 100000, 12345678, decimals, negatives. Use `intl` `en_IN` if `intl` is already a dependency, else a pure Dart formatter (no new dependency for this).
- Dates: "May 2026" strings derive from `DateTime.now()` via one `formatMonthYear`/`formatDay` helper. Remaining sample amounts stay mock until the owning module wires them (FE-017) but MUST go through `formatInr`.
- The U+20B9 glyph must render on web and Android (Roboto includes it; if a fallback glyph shows, add `fontFamilyFallback`).

FE-025 (misnamed alias): REMOVE `app/theme.dart`'s alias; real `buildDarkTheme()` and `buildLightTheme()` live in `core/theme/`; `SpenticalsApp` uses `theme`, `darkTheme`, `themeMode`. See THEME_DESIGN_DECISIONS.md. A grep for the old alias behaviour must find nothing.

## f. INT-001 brand name and task counts

- Spenticals is canonical. `resources/*.html` are the owner's original design assets: do NOT rewrite them (historical; renaming files breaks references and provenance). The CTO adds `resources/README.md` (this branch): "These are the original design references. They say BudgetPro; the product name is Spenticals. Read every BudgetPro in these files as Spenticals. Do not edit them; new designs go under `design/` and use Spenticals only."
- Our own docs and code say Spenticals; tracker mentions of BudgetPro are explanatory and stay.
- Task-count mismatch (82 vs 86): `resources/Spenticals_Tracker.xlsx` is the master task list (86 rows per the review); modules 1-17 in PROGRESS_TRACKER.md are the delivery view. No code impact. Recorded in INT-001 as resolved.

## g. Deferral records (owner sign-off 2026-10-13)

| ID | Target | Owner of target | Exact BUG_TRACKER status wording |
|----|--------|-----------------|----------------------------------|
| FE-017 | Each feature module (1 Groups ... 15) wires its own pages: repository + Riverpod provider + loading/empty/error states | Sr FE Dev per module | `Deferred (per module 1-15; owner sign-off 2026-10-13)` |
| BE-031 | Module 5 Transactions/expenses: Flyway migration makes `transactions` the single Expense table, type INCOME/EXPENSE | Sr Dev | `Deferred (module 5; owner sign-off 2026-10-13)` |
| INT-005 | Module 17 Production readiness: CI sets `SPENTICALS_TEST_REQUIRE_PG=true` and `SPENTICALS_TEST_PG_URL`, runs backend + Flutter suites | Sr Dev | `Deferred (module 17; owner sign-off 2026-10-13)` |
| FE-027 | Owner-side: run the app on a phone/emulator; UI Tester supplies a checklist | Owner | `Deferred (owner-side device test; owner sign-off 2026-10-13)` |
| FE-028 | Owner-side: enable Windows Developer Mode | Owner | `Deferred (owner-side environment; owner sign-off 2026-10-13)` |

These do not block P0 closure. Because FE-017 is deferred, FE-013/018/019/020 are required for P0 only on the pages listed in the definition of done: Transactions `+` navigates to Add Expense, no no-op `onPressed` remains on the Phase 1/2 screens (each control either works, navigates, or is visibly disabled with a "coming soon" tooltip), Add Expense has a real validated form that returns to the list (local state until module 5), and auth/profile pages have loading/error states. Full wiring is per module.

## h. Merge plan, order, definition of done

Branches (each in its own worktree; owners keep existing branch names; the CTO records final names in PROGRESS_TRACKER.md):
1. `feature/p0-closure-docs` (decisions, theme docs, trackers) - merged FIRST so everyone works from the same trackers.
2. Backend dev branch (hardening batch 5, BE-023/024/026/029, docs for 025/027/028/030) - SECOND, after the Backend Tester re-verifies the bugs it fixes.
3. `test/login-logout` (Backend Tester suites) - THIRD, rebased on the merged backend branch, all green.
4. Frontend dev branch, non-theme work (FE-013..016, 018..023, 026, 029 docs, FE-025 file split with no visual change, OTP resend countdown) - FOURTH, after UI Tester verification.
5. `test/ui` (UI Tester suites) - FIFTH, rebased on 4.
6. `feature/p0-theme` (light theme + toggle, built to APPROVED UX-THEME designs) - SIXTH, after the UI Tester confirms it matches the design exactly and all dark-theme tests still pass.
7. Final full verification, then the CTO closes P0 (local tag `p0-closure-complete`; never push).
Rule: a branch is merged only after its predecessor, rebased on the new `v_0.0.1` tip, full suites green.

Tracker conflicts (BUG_TRACKER.md, PROGRESS_TRACKER.md, UIUX_REVIEW_TRACKER.md are edited by several branches):
- Each person edits ONLY the status cell of rows they own and appends new rows at the END of the right section; no reordering or reformatting of tables.
- ID blocks avoid collisions: Backend Tester new bugs BE-040..BE-069; UI Tester FE-040..FE-069; either on integration INT-010..INT-029. IDs are never reused.
- The CTO resolves tracker conflicts by hand at merge time keeping both sides (no `merge=union`: it duplicates edited rows). Developers rebase before asking for merge. Only the CTO edits PROGRESS_TRACKER.md (devs put notes in their handback).

Test locations and naming:
- Backend: `backend/src/test/java/com/spenticals/**/*Test.java` (single Surefire run). Backend Tester suites in `.../auth/e2e/` named `*E2ETest`. Real-Redis store tests keep an explicit guard; the Dev documents the exact env var in LOCAL_SETUP.md.
- Flutter: `frontend/test/**/*_test.dart`; per-page widget tests in `frontend/test/features/<feature>/`; UI Tester suites in `frontend/test/ui/` and browser/e2e in `frontend/integration_test/`; theme tests in `frontend/test/core/theme/` (AA contrast of every role pair computed in a test, for both themes).
- Every suite has a one-line run command in `backend/LOCAL_SETUP.md` or `frontend/README.md`.

Final full verification is run by the CTO (not the developers) on the merged `v_0.0.1` tip in a clean worktree: `mvn test` with `SPENTICALS_TEST_REQUIRE_PG=true`; `flutter analyze`; `flutter test`; then the Backend Tester and UI Tester each run their e2e suite once against a local instance and report counts.

Definition of done for closing P0:
1. Every bug outside section g is `Fixed (merged) <hash>`, `Accepted (documented)` or `Won't fix (documented)`; each Fixed bug has the responsible tester's re-verification note.
2. Backend `mvn test` green with 0 skipped; `flutter analyze` clean; `flutter test` green; e2e/UI suites runnable with documented commands and green.
3. Light theme + toggle merged, matching approved UX-THEME designs, AA contrast tests green, dark theme visually unchanged.
4. FE-029 and BE-025/027/028/030 documentation in place; INT-001 resolved; `resources/README.md` exists.
5. Trackers updated, deferrals recorded with sign-off, no uncommitted developer work left in any worktree, local tag set.

## Addendum 2026-10-13: BE-042 / BE-045 (from the Auth Tester, branch test/login-logout)

### BE-042 login throttling - FIX now (minimal lockout); full Bucket4j limiter stays in module 17
Decision: implement a small failed-login throttle now, reusing the atomic `VerificationCodeStore.increment` (fixed window) and `remainingTtl` (added for BE-029). The general request rate limiter (`rate-limiter.*`, Bucket4j, covering register, forgot-password, otp/send per IP) is deferred to module 17 with a code comment on the unused properties; its tracker note stays under INT-005/module 17.

Design (exact):
- Three fixed-window failure counters, all keys hashed like the OTP keys (no raw username/IP in Redis), prefix `login-fail:`:
  1. pair: identifier + client IP, limit **10** failures per **15 min**;
  2. identifier alone (backstop against distributed guessing of one account), limit **50** per 15 min;
  3. client IP alone (spraying many usernames), limit **100** per 15 min.
  The pair counter is the normal limit, so an attacker cannot lock a victim out from their own IP alone for long: they only exhaust their own pair; the identifier-wide limit of 50 is the only way to lock a victim, and it needs 50 failures.
- Identifier = lower-cased, trimmed username/email exactly as `findByUsername` normalizes. Client IP = `request.getRemoteAddr()` only; forwarded headers are honoured only if the deployment configures `server.forward-headers-strategy` (never parse `X-Forwarded-For` by hand; document in LOCAL_SETUP.md that behind a proxy this must be set).
- Flow in `login` (before the password check): read the three counters (needs a `getCounter(key)` that returns 0 when absent; add to both stores, Redis `GET` parsed as long, memory equivalent). If any is >= its limit -> throw `TooManyRequestsException` (the BE-029 class): HTTP **429**, `Retry-After` = largest remaining TTL among the exceeded counters (ceil, min 1), ApiResponse error shape, message "Too many failed login attempts. Try again in N minutes." (N = ceil minutes). The lock is checked BEFORE the password, so a correct password during lockout is also refused (standard).
- On a failed attempt (wrong password, unknown user, inactive user: all identical, enumeration-safe) increment all three counters (TTL 15 min set on creation only, no extension). Unknown users are counted and locked exactly like known ones, and keep the existing dummy-hash timing parity. On success: delete the pair counter only (identifier and IP counters expire naturally).
- Lock duration = remainder of the fixed window (at most 15 min). No permanent lock and no account status change, so no support burden and no DoS-by-lockout beyond 15 min.
- Config under `spenticals.security.login-throttle.*`: `enabled` (env `LOGIN_THROTTLE_ENABLED`, default true), `window-minutes` (`LOGIN_WINDOW_MINUTES`, 15), `max-failures-per-identifier-ip` (`LOGIN_MAX_FAILURES`, 10), `max-failures-per-identifier` (`LOGIN_MAX_FAILURES_IDENTIFIER`, 50), `max-failures-per-ip` (`LOGIN_MAX_FAILURES_IP`, 100). Validated > 0 at startup. Tests set generous limits or disable.
- Store outage: the throttle fails CLOSED with the existing generic 503 (login already needs Redis for the refresh session, so no new failure mode).
- Interaction: separate key prefix from the OTP cooldown and OTP attempts; the OTP cooldown/attempts are unaffected and `otp/verify` keeps its own attempt limit. Refresh/logout/me are not throttled here.
- App (Frontend Dev): on login 429 show the server message in a friendly banner, parse `Retry-After`, disable the Log In button with a visible countdown ("Try again in 14:32", screen-reader friendly, announced when it re-enables), keep the typed username, never clear the session, never treat 429 as offline; same 429 handling component as the OTP resend countdown (reuse). Widget test with a fake 429.
- Tests: 10 wrong passwords then the 11th (even correct) -> 429 with `Retry-After` in [1, 900]; 429 body shape; unknown user locked after 10 identically (same status/body shape/headers as a known user); inactive user counts; success resets the pair counter; another IP is not locked by the pair counter; identifier limit 50 across many IPs; IP limit across many usernames; concurrent 30 wrong attempts never exceed limit+small in-flight (counter atomic: exactly limit attempts evaluated); window expiry unlocks (memory fake clock; Redis 1 s window in the real-Redis test); counters hold no raw username/IP; disabled flag; Redis down -> 503; OTP cooldown independent.
- Rejected: permanent or admin-unlock lockout (DoS, support cost); per-identifier only (lets anyone lock any victim); exponential backoff (stateful, more code); CAPTCHA (needs a vendor); implementing Bucket4j now (large surface, global behaviour change, module 17 scope).
- OWNER DECISION PENDING (default: 10 failures per identifier+IP per 15 min; 50 per identifier; 100 per IP; locks last until the window ends). All configurable.

### BE-045 access JWT of a later-banned account works up to 15 min - ACCEPT + document, plus one zero-cost check
Decision: accept as a known limitation of the stateless access-token design; do NOT add a denylist or a per-request status lookup now. No ban/deactivate feature exists yet (users can only be ACTIVE today), so a denylist would be speculative. Revisit when module 16/17 adds account administration: then add a per-user `tokenVersion` claim (same remedy as BE-028).
Zero-cost safeguards the Dev must verify or add: (1) `/users/me` and any endpoint that already loads the `User` row must reject a non-ACTIVE user with 401 (no extra DB hit; if the row is already loaded this is one `if`); (2) `/auth/refresh` must refuse a non-ACTIVE user and `login` already does; (3) when an account is later deactivated, the deactivation code must revoke its refresh sessions (note in the code/doc for the future module). Tests for (1) and (2) with a user set INACTIVE after token issue (the Tester's existing BE-045 case is updated: /users/me -> 401 if the row is loaded; otherwise documented).
Exact documentation wording (LOCAL_SETUP.md "Known limitations", merged with BE-028): "Access tokens are stateless JWTs. If an account is deactivated or banned after a token was issued, endpoints that do not load the user row keep accepting that token until it expires (default 15 minutes, `JWT_ACCESS_TOKEN_TTL_MINUTES`). Refresh and login refuse inactive accounts immediately, so the exposure is bounded by the access-token lifetime. Instant invalidation requires a per-user `tokenVersion` claim checked on each request (planned with account administration)." Status: Accepted (documented), with the check in (1)/(2) fixed.
