# BudgetMe Progress Tracker (module-wise)

Status: ⬜ Not started · 🟨 In progress · 🟦 In review (CTO) · ✅ Merged to v_0.0.1
Done = backend endpoints + Flutter screens wired + unit/integration tests passing + CTO approved + merged.

Workflow per module: Developer builds on `feature/<module>` → Tester writes unit + integration tests → CTO reviews against design and goal → commit → merge to `v_0.0.1` (integration branch).

| # | Module | Branch | Dev | Test | CTO review | Merged |
|---|--------|--------|-----|------|------------|--------|
| 0.1 | Auth security fixes (OTP/reset token leak, enumeration, OTP attempt limit) | feature/p0-auth-security | ✅ | ✅ | ✅ | ✅ |
| 0.2 | Secrets via env vars, no hard-coded defaults | feature/p0-config-secrets | ✅ | ✅ | ✅ | ✅ |
| 0.3 | Flyway migrations (V1 schema for existing tables) | feature/p0-flyway | ✅ | ✅ | ✅ | ✅ |
| 0.4 | docker-compose (Postgres + Redis) | feature/p0-docker-compose | ✅ | ✅ | ✅ | ✅ | compose verified on Docker 29.8 (PG 16.4, Redis 7.4) during P0 hardening |
| 0.5 | OTP / refresh-token stores on Redis | feature/p0-redis-stores | ✅ | ✅ | ✅ | ✅ | Redis paths (Lua, GETDEL, TTLs) later verified against real Redis 7.4 |
| 0.6 | Fix backend test crash + Flutter widget test | feature/p0-test-fixes | ✅ | ✅ | ✅ | ✅ |
| 0.8 | App session handling (restore, route guards, token refresh, log level) | feature/p0-app-session | ✅ | ✅ | ✅ | ✅ |
| 1 | Groups (create, invite, roles, tenant isolation) - P1. BACKEND: Dev done, Test done on `feature/groups-v1` (see `docs/groups/GROUPS_API.md`). FRONTEND (Groups screens wired to the real API): Dev done, tests done on `feature/groups-fe` (see `docs/groups/GROUPS_FRONTEND.md`); CTO review and merge of both PENDING | feature/groups-v1 + feature/groups-fe | ✅ backend + frontend | ✅ backend + frontend | ⬜ | ⬜ |
| 2 | Categories (tree, icons, system defaults) — P1, after Groups, NOT STARTED | feature/categories | ⬜ | ⬜ | ⬜ | ⬜ |
| 3 | Plans | feature/plans | ⬜ | ⬜ | ⬜ | ⬜ |
| 4 | Budget allocations + summary | feature/budgets | ⬜ | ⬜ | ⬜ | ⬜ |
| 5 | Transactions / expenses | feature/transactions | ⬜ | ⬜ | ⬜ | ⬜ |
| 6 | Home dashboard (real data) | feature/dashboard | ⬜ | ⬜ | ⬜ | ⬜ |
| 7 | Notifications (in-app → push → email) | feature/notifications | ⬜ | ⬜ | ⬜ | ⬜ |
| 8 | Recurring + group splits | feature/recurring-splits | ⬜ | ⬜ | ⬜ | ⬜ |
| 9 | Reports + export | feature/reports-export | ⬜ | ⬜ | ⬜ | ⬜ |
| 10 | Receipt uploads | feature/receipts | ⬜ | ⬜ | ⬜ | ⬜ |
| 11 | Loans | feature/loans | ⬜ | ⬜ | ⬜ | ⬜ |
| 12 | Investments | feature/investments | ⬜ | ⬜ | ⬜ | ⬜ |
| 13 | Offline sync | feature/sync | ⬜ | ⬜ | ⬜ | ⬜ |
| 14 | Rules engine | feature/rules-engine | ⬜ | ⬜ | ⬜ | ⬜ |
| 15 | AI insights | feature/ai-insights | ⬜ | ⬜ | ⬜ | ⬜ |
| 16 | SMS/WhatsApp OTP, icon manager, configurable widgets | feature/extras | ⬜ | ⬜ | ⬜ | ⬜ |
| 17 | Production readiness (rate limit, audit, Swagger, Dockerfile, CI, coverage) | feature/prod-readiness | ⬜ | ⬜ | ⬜ | ⬜ |

## P0 CLOSED - 2026-10-13
Integration branch `v_0.0.1`; hardening merge commit `6634f8b` (merge of `feature/p0-hardening` @ c0e641d); local tag `p0-complete`. Nothing pushed.

**Delivered:** modules 0.1-0.6 and 0.8 (auth security, secrets via env, Flyway, docker-compose, Redis stores, test fixes, app session handling) plus four hardening rounds: concurrency-safe OTP (atomic attempt counting, single-use consume, HMAC-hashed OTP in Redis), atomic Redis refresh sessions with a per-user index, password reset revokes all refresh sessions, 401 for invalid/expired tokens, real 400/404/405/415/500 statuses in the ApiResponse shape, public health probes, forgot-password timing parity, UI fixes (nav overlap, field labels, profile dialog, greeting, login-mode and offline-startup handling). See BUG_TRACKER.md for the individual bugs.

**Final test counts (merged v_0.0.1):** backend `mvn test` 199 run, 0 failures, 0 skipped (BUDGETME_TEST_REQUIRE_PG=true, scratch DBs on native Postgres); Flutter `flutter analyze` clean, `flutter test` 122 passed. The pre-merge run on c0e641d gave identical numbers. Independent Docker and Chrome testers found no functional or security bugs at c0e641d.

**Carried-over open items:**
- Docker compose is now verified on Docker 29.8 / PG 16.4 / Redis 7.4 (the earlier "never run" notes are obsolete); Redis Lua/GETDEL/TTL paths are verified against a real Redis.
- Flutter verified on Chrome (web) only; never run on a phone/emulator. The Windows desktop build needs Developer Mode (`flutter pub get` exits non-zero there, harmless).
- Owner DB `budgetMe_0.0.1` was recreated for Flyway validate.
- CI must set `BUDGETME_TEST_REQUIRE_PG=true` (and `BUDGETME_TEST_PG_URL`); no CI exists yet (module 17).
- Open low/info items are in BUG_TRACKER.md (BE-023..026, BE-029, FE-013..029, INT-001, INT-003, INT-005). The Developers' uncommitted work (hardening batch 5, UI batch A, branches `test/login-logout` and `test/ui`) is NOT part of P0 and is not merged.

## P0 closure program (started 2026-10-13)
Owner instruction: resolve ALL open P0 bugs and merge them BEFORE P1 (Groups). Details and rationale: `docs/p0-closure/CTO_DECISIONS.md`, `THEME_DESIGN_DECISIONS.md`, `THEME_DESIGNER_BRIEF.md`.

**Scope:** fix BE-023, BE-024, BE-026, BE-029 (30 s OTP resend cooldown); FE-013..016, 018..023, 026; FE-024/025 light theme + toggle (design flow); document BE-025/027/028/030 and FE-029; resolve INT-001, INT-003. **Deferred with owner sign-off (not blocking):** FE-017 (per module), BE-031 (module 5), INT-005 (module 17), FE-027 and FE-028 (owner-side).

**Workstreams:** Senior Dev (backend): hardening batch 5 + BE-023/024/026/029 + LOCAL_SETUP.md limitations. Senior Frontend Dev: FE items, theme refactor steps 1-4 (no visual change), then light theme + toggle against APPROVED designs, OTP resend countdown. Backend Tester: re-verify backend fixes, `test/login-logout` suites. UI Tester: `test/ui` suites, verify builds match approved designs, theme/persistence/no-flash checks. Designer: UX-THEME-1..13. CTO: design reviews, merges, final verification.

**Order / merge sequence:** (1) feature/p0-closure-docs, (2) backend dev branch, (3) test/login-logout, (4) frontend dev branch (non-theme), (5) test/ui, (6) feature/p0-theme, (7) CTO final verification and local tag p0-closure-complete. Designs UX-THEME-1 and 2 first; frontend theme build waits for approval.

**Definition of done:** all non-deferred bugs Fixed (merged) and re-verified by the responsible tester or Accepted/Won't fix (documented); backend `mvn test` and `flutter analyze` + `flutter test` green; e2e/UI suites runnable and green; light theme + toggle merged and matching approved designs with AA contrast tests; trackers updated; no uncommitted developer work.

**Status:** docs/decisions delivered; implementation not started by this step. P1 (Groups) stays NOT STARTED until the definition of done is met.

## Team structure and flow (from 2026-10-13)
Roles: CTO (reviews, merges, owns decisions), Senior Dev (backend), Senior Frontend Dev, Senior Tester (backend), Senior UI Tester, Senior UI/UX Designer.
Flow per module/feature: Designer designs -> CTO approves the design -> Frontend Dev builds to the approved design -> Backend Dev builds the endpoints -> Testers verify (the UI Tester checks the build matches the approved design) -> CTO reviews and merges into `v_0.0.1`. Trackers at the repo root: `BUG_TRACKER.md` (backend/UI/integration bugs; testers report, developers fix, the reporter re-verifies) and `UIUX_REVIEW_TRACKER.md` (design IDs UX-<module>-<n> and review rounds).

## Next phase: P1 - IN PROGRESS (Groups backend built on `feature/groups-v1`, 2026-11-28)
1. Groups (module 1): backend built on `feature/groups-v1` and frontend wired on `feature/groups-fe` (Groups list, create, join by code, detail with invite code, members, leave, delete; split screen still mock-backed). Dev and tests done on both; awaiting CTO review and merge. Then 2. Categories (module 2), which will use `GroupAccessService` for tenancy.

## Design decisions log (CTO)
| Date | Decision | Rationale |
|------|----------|-----------|
| 2026-10-12 | Product name: **BudgetMe** | Matches code, packages and tracker. Design docs/UI files saying "BudgetPro" are to be treated as BudgetMe. |
| 2026-10-12 | Money entries use one **Expense** table with `type` = INCOME or EXPENSE | Owner decision: income and expense are added and handled in the same table. |
| 2026-10-12 | Password hashing: **BCrypt** | Already implemented; owner decision. |
| 2026-10-12 | OTP attempt counter stays non-atomic (peek+put) for now | Single-instance in-memory store; worst case a few extra guesses in a race. Make atomic with Redis INCR in module 0.5 (Redis stores). |
| 2026-10-13 | Redis stores (0.5): keys hashed (SHA-256), atomic OTP counter via Lua INCR+PEXPIRE, `budgetme.stores.type` default redis | Verified with mocks only; no local Redis available. Redis outage -> 503 via ApiExceptionHandler. |
| 2026-10-13 | CTO review 0.5: (a) keep `budgetme.stores.type=redis` default in ALL profiles (no silent fallback; local devs run `docker compose up -d` or set BUDGETME_STORES_TYPE=memory). (b) invalid stores.type fails startup in every profile naming the property and allowed values (SecretsValidator). (c) refresh value is now `epoch|userId|email` (email last, split limit 3); corrupt value -> invalid session -> 401, never 500. (d) accepted: refresh token is consumed before user lookup, so a transient DB failure burns the token and the client logs in again (one-time use is the safer side). (e) forgot-password is best-effort on Redis failure for existing accounts: logs and returns the same generic 200 as unknown accounts (no outage enumeration oracle). (f) Redis outage -> generic 503 and register rolls back: accepted. Lua script (INCR, PEXPIRE only when count==1, returns Long, KEYS[1]/ARGV[1]=ms) reviewed by reading. Lua, GETDEL and real TTLs verified with mocks/fake only - no Redis on this machine. |
| 2026-10-12 | `/login` returns the same generic "Invalid username or password" for inactive and unknown users | Fixed in module 0.1 review (tiny, safe); no client depends on the old message. |
| 2026-10-12 | Surefire fork crash left to module 0.6 | Fixed in 0.6: surefire pinned to 3.5.4 (3.5.5 fork broken); plain `mvn test` works. |
| 2026-10-13 | CTO review 0.6: (a) surefire pinned to 3.5.4 via `maven-surefire-plugin.version` property (Boot-managed 3.5.5 fork crashes here); accepted, REVISIT ON EACH SPRING BOOT BUMP (try removing the pin). (b) JpaSchemaTest verified running 2 tests, passing, with Postgres up; all 14 concrete test classes match expected counts (abstract contract tests run via subclasses). The earlier "0 tests" was not reproducible; most likely Postgres unreachable (class-level assumption skips). Added `BUDGETME_TEST_REQUIRE_PG=true` guard in ScratchDb so CI fails instead of silently skipping DB tests. (c) ScratchDb default creds postgres/root are test-only and env-overridable: accepted. (d) Test log noise (~1500 INFO lines) deferred; not trivially safe to tune. |
| 2026-10-12 | Module 0.2: required prod settings validated by an `EnvironmentPostProcessor` (`SecretsValidator`, registered in META-INF/spring.factories), not a bean | Spring Boot binds an unresolved `${VAR}` as literal text, so a bean-level check ran too late (Hibernate dialect error). The post-processor runs before any bean/DataSource init, treats blank or `${...}` as missing, and lists every missing env var in one message. In-code default JWT secret removed; dev defaults live only in application-local.yml. |
| 2026-10-13 | Module 0.3 (a): baseline version 1, `baseline-on-migrate` only in `application-local.yml` | Non-local environments refuse a non-empty schema with no history (safe). Locally a hand-built DB is adopted as V1, then V2+ run and Hibernate `validate` reports any drift; if it doesn't match, drop and recreate the local DB (Flyway then builds it). |
| 2026-10-13 | 0.3 (b): native PG enum types kept | Entities map enums with `PostgreSQLEnumJdbcType`, so varchar is not an option. Cost: `ALTER TYPE ADD VALUE` is fine, but removing/renaming values needs a type swap migration (create new type, `ALTER COLUMN ... USING`, drop old) and `ADD VALUE` cannot be used in the same transaction as its first use. |
| 2026-10-13 | 0.3 (c): V2 adds unique index `uq_users_email_lower` on `lower(email)` | Lookups are `findByEmailIgnoreCase` and the service already lower-cases on register; the DB now enforces it. V2 fails if existing rows differ only by case (merge them first). Tested. |
| 2026-10-13 | 0.3 (d): no extra CHECK constraints / ON DELETE rules / NOT NULL on status columns now | Deferred to the owning feature module (groups, budgets, loans, notifications...) so rules match real delete/lifecycle semantics. Status columns stay nullable-with-default to match current entities. |
| 2026-10-13 | 0.3 (e): `transactions` table/entity left as is | Module 5 will rename/replace it with the single Expense table (type INCOME/EXPENSE) via a new migration. Not redesigned in P0. |
| 2026-10-13 | 0.3 (f): DB tests skip when Postgres is unreachable | Guard only connects to the `postgres` maintenance DB and creates/drops `budgetme_tester_*` (drop refuses other names); never touches `budgetMe_0.0.1`. |
| 2026-10-13 | 0.4 (a): local Postgres major = **16** (image `postgres:16.4`) | Flyway warns above PG 17; 16 is supported. (Dev machine's native PG is 18.3; tests pass there.) Bump deliberately together with a Flyway upgrade. |
| 2026-10-13 | 0.4 (b): `docker-compose.yml` at repo root; project `budgetme`; ports bound to 127.0.0.1; dev-default creds overridable via root `.env` (now git-ignored) | One-command `docker compose up -d`. Redis uses `sh -c "exec redis-server ... ${REDIS_PASSWORD:+--requirepass ...}"`: empty or set password both valid; `$$` escapes compose interpolation. |
| 2026-10-13 | 0.4 (c): OPEN ITEM for owner's P0 review: run `docker compose up -d` on a Docker machine and confirm both services healthy | Docker unavailable here; compose was never executed, only reviewed by reading. |
| 2026-10-13 | CTO review 0.8: (a) unknown/typo `APP_ENV` now fails closed to `prod` (logs off), with debug-mode warning; unset still defaults to `local`. (b) startup `/users/me` first-attempt 401 keeps tokens (interceptor already clears them on a definitive refresh rejection; transient refresh failure keeps session); only 401-after-retry or 403 clears. (c) accepted for P0: startup network error shows login without an offline/retry state; tokens are kept and only replaced on successful login - follow-up for offline-sync module 13. (d) accepted: deep link during session load lands on home (target lost). (e) refresh failure expires session only on 400/401/403 (404/5xx/network keep it, so a bad deploy does not mass-logout); accepted. (f) `_refresh`/`_expire` now tolerate secure-storage exceptions; router is default-deny (every non-public path requires auth; all 18 routes classified); docs updated. |
| 2026-10-13 | CTO closure review of P0 hardening (diff v_0.0.1...c0e641d): APPROVED, no blockers. Checked: no secrets added (only placeholders in .env.example), test-only code (TestOnlyRoutes, fakes) lives in src/test, no new public endpoints (only /actuator/health/** probes, health details not exposed), 401/403/JSON-error behaviour matches the owner decision (unauthenticated unknown routes = 401), LOCAL_SETUP.md matches the code (Redis value formats, 503 behaviour, dev-codes caveat). | Closure review; logged INT-004 (devResetToken reveals account existence in local profile only: accepted, documented) and INT-005 (CI must set BUDGETME_TEST_REQUIRE_PG). |
| 2026-10-13 | Hardening deploy note: refresh/OTP/reset Redis value formats changed; existing refresh sessions are invalidated on deploy (users log in again), outstanding OTP/reset tokens fail closed. Rotating JWT_SECRET also invalidates outstanding OTPs (HMAC key derives from it). Accepted. | No production deployment exists yet, so no user impact today. |
| 2026-10-13 | P0 CLOSED: merge `6634f8b` on v_0.0.1, tag `p0-complete`; developers' later uncommitted work and test branches intentionally excluded from P0. Next: P1 Groups then Categories, via the new design -> frontend -> backend -> CTO flow. | Owner request to close the P0 phase. |
| 2026-11-28 | Groups D1 (owner): every user owns a **PERSONAL group** ("Personal"), created in the registration transaction (user is ADMIN and owner); V3 backfills one for every existing user. A PERSONAL group cannot be left, gets no other members, cannot be deleted by itself, has no invite code (never shown, never accepted). | Personal data lives in the same tenant model as shared data, so later modules need exactly one rule (membership of a group). One active PERSONAL group per owner is enforced by a partial unique index. Deleting the account is out of scope. |
| 2026-11-28 | Groups D2 (owner): roles **ADMIN** (manages group, members, roles, invite code; can delete) > **EDITOR** (create/edit data inside the group) > **VIEWER** (read only). Reusable check: `GroupAccessService.requireMember / requireRole(groupId, user, minRole)` (+ `...ForUpdate` variants that lock the group row). | One tenancy check for every module. Non-members (unknown, foreign or archived group) always get the same 404 "Group not found" (existence never leaks); a member with too low a role gets 403. |
| 2026-11-28 | Groups D3 (owner): the **last ADMIN** cannot leave, be demoted or be removed (409 with a clear message); the last admin MAY delete the whole group. | Enforced in the service under `SELECT ... FOR UPDATE` on the group row (count admins, then write, one transaction), so two admins cannot race the group to zero admins; a deferred constraint trigger in V3 is the database-level safety net. Verified by concurrency tests; the tests fail when the lock is removed. |
| 2026-11-28 | Groups D4 (owner): invites are a **shareable code only** (`groups.invite_code`, rotatable). New members join as VIEWER, never silently as EDITOR; an ADMIN promotes. Other channels (e-mail, phone) are NOT built, but `GroupMemberService.addMember(group, user, role, invitedBy)` is the single entry point for new memberships, so a later channel only has to validate its own token and call it. | Code: 12 characters from a 31-character alphabet without look-alikes (0/O, 1/I/L), `SecureRandom`, about 59 bits, unique index. Join is rate limited per user (10) and per IP (30) per 15 minutes on the existing Redis/memory store (429 + Retry-After). |
| 2026-11-28 | Groups D5 (owner): deleting a group is a **soft delete** (`deleted_at`). Archived groups vanish from lists and answer 404 on every endpoint, also to their former admins; joining with their code is 404. Rows are kept. | Reversible by an operator; avoids cascading deletes before the data modules exist. The invite code of an archived group stays reserved (unique index). |
| 2026-11-28 | Groups impl. choices (developer, for CTO review): (a) joining twice is **idempotent** (201 first time, 200 afterwards, role unchanged), not a 409; (b) a malformed, unknown, rotated, archived or PERSONAL invite code is the same 404; (c) other members' e-mail addresses are returned to ADMINs only, everyone else sees the display name; (d) `GroupRepository`/`GroupMemberRepository` extend `Repository`, not `JpaRepository`, so there is no `findById`/`findAll` that could return a group without a membership check; (e) PATCH accepts `name` and `settings` (replaces the whole object, max 4096 JSON characters); (f) no limit on groups per user yet. | See `docs/groups/GROUPS_API.md`. |

## UI redesign v2 (branch `feature/ui-redesign-v2`) - READY FOR OWNER REVIEW, not merged
- Scope: new bottom nav; 5 new mock-backed screens (Group split, Recurring, Rules, Insights, Receipt); restyle of Home, Activity, Budget, Add expense, Profile, Loans, Reports, Notifications, Categories, Icon manager, Investments, Export, Sync and light touches on Login, Onboarding, OTP, Forgot password. Mockups: `design/v2/`.
- Testing: 5 rounds by the UI tester (`UI_TEST_REPORT_v2.md`). Round 5: analyze 4 info only, 703 tests passed / 1 skipped, web build OK, 230/230 on the route matrix (320x568 at 2.0x and 360x740, light and dark). All Critical/High/Medium bugs closed.
- New screens, Loans, Reports, Notifications, Investments, Export and Sync run on MOCK repositories; no backend wiring yet. Export download, Mark all read and the Wi-Fi switch are stubs.
- Known gaps vs mockups: Login has no Sign in / Create account control; Onboarding has no envelope illustration; OTP has no masked-number line; Forgot password is still 3 steps with no Confirm field; Add expense has no payment-method field; Reports keeps the old period pills; Categories uses the old seed list; Profile counts and stats strip show placeholders.
- Open decisions for the owner: (1) text hierarchy is flatter after the app-wide contrast change (secondary and tertiary text close together); (2) group-split segmented control is 44 px, below Android's 48 px; (3) Add expense Save is enabled before the form is valid.
