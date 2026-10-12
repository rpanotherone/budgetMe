# BudgetMe Progress Tracker (module-wise)

Status: ⬜ Not started · 🟨 In progress · 🟦 In review (CTO) · ✅ Merged to v_0.0.1
Done = backend endpoints + Flutter screens wired + unit/integration tests passing + CTO approved + merged.

Workflow per module: Developer builds on `feature/<module>` → Tester writes unit + integration tests → CTO reviews against design and goal → commit → merge to `v_0.0.1` (integration branch).

| # | Module | Branch | Dev | Test | CTO review | Merged |
|---|--------|--------|-----|------|------------|--------|
| 0.1 | Auth security fixes (OTP/reset token leak, enumeration, OTP attempt limit) | feature/p0-auth-security | ✅ | ✅ | ✅ | ✅ |
| 0.2 | Secrets via env vars, no hard-coded defaults | feature/p0-config-secrets | ✅ | ✅ | ✅ | ✅ |
| 0.3 | Flyway migrations (V1 schema for existing tables) | feature/p0-flyway | ✅ | ✅ | ✅ | ✅ |
| 0.4 | docker-compose (Postgres + Redis) | feature/p0-docker-compose | ✅ | ✅ | ✅ | ✅ | compose not run — Docker unavailable |
| 0.5 | OTP / refresh-token stores on Redis | feature/p0-redis-stores | ✅ | ✅ | ✅ | ✅ | Redis paths (Lua, GETDEL, TTLs) verified with mocks/fake only - no Redis available |
| 0.6 | Fix backend test crash + Flutter widget test | feature/p0-test-fixes | ✅ | ✅ | ✅ | ✅ |
| 0.8 | App session handling (restore, route guards, token refresh, log level) | feature/p0-app-session | ✅ | ✅ | ✅ | ✅ |
| 1 | Groups (create, invite, roles, tenant isolation) | feature/groups | ⬜ | ⬜ | ⬜ | ⬜ |
| 2 | Categories (tree, icons, system defaults) | feature/categories | ⬜ | ⬜ | ⬜ | ⬜ |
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

**P0 complete.** Open items for the owner: Docker/compose never run; Redis paths verified with mocks only; Flutter app never run on a device/emulator; `budgetMe_0.0.1` DB may need recreating for Flyway validate; CI should set BUDGETME_TEST_REQUIRE_PG=true.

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
