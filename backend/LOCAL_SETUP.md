# Local setup

## Prerequisites
- JDK 21, Maven, Docker with Compose v2 (`docker compose`), Flutter SDK (for the app).
- Windows: right after installing Docker Desktop, `docker` is usually NOT on `PATH` in terminals that were already open.
  Open a NEW terminal; if it still isn't found, add `C:\Users\<you>\AppData\Local\Programs\DockerDesktop\resources\bin`
  (or `C:\Program Files\Docker\Docker\resources\bin`, depending on the install) to `PATH`, or call `docker.exe` by full path.

## Environment variables: what reads what (important)
**The backend does NOT read any `.env` file** (Spring Boot does not). Backend settings come from real environment
variables (exported in your shell / set in your IDE run configuration / `-D` or `--` arguments). The only `.env` that is
read is the repo-root `.env`, and **only by `docker compose`**. `backend/.env.example` is a reference list of variable
names, not a file the app loads.

## Start infrastructure
From the repo root:

    docker compose up -d
    docker compose ps        # both services should be "healthy"

Starts Postgres 16 (`127.0.0.1:5432`) and Redis 7 (`127.0.0.1:6379`), localhost-only, with named volumes
`postgres_data` / `redis_data`. Dev-only credentials default to the `local` profile values
(DB `spenticals_0.0.1`, user `postgres`, password `root`; Redis no password). Override with `DB_NAME`,
`DB_USERNAME`, `DB_PASSWORD`, `DB_PORT`, `REDIS_PORT`, `REDIS_PASSWORD` in a root `.env` (git-ignored, read by compose
only) or in your shell. If you change them, give the *app* matching values through real environment variables:
`DB_USERNAME`, `DB_PASSWORD`, `REDIS_PORT`, `REDIS_PASSWORD`, and a full `DB_URL`
(e.g. `jdbc:postgresql://localhost:<DB_PORT>/<DB_NAME>`) — `DB_PORT`/`DB_NAME` are compose-only, the app does not read them.

### A native Postgres already uses port 5432
> **WARNING:** if a Postgres is installed natively on 5432 (same `postgres`/`root` defaults are common), the app and the
> tests will silently connect to THAT server unless you override the URL. Nothing fails; you just use the wrong database.

Run the compose Postgres on another port and point the app (and tests) at it explicitly:

    # root .env (or exported in the shell that runs docker compose)
    DB_PORT=5433

    # the shell / IDE run config that starts the app
    DB_URL=jdbc:postgresql://localhost:5433/spenticals_0.0.1

    # tests (server URL incl. the maintenance DB)
    SPENTICALS_TEST_PG_URL=jdbc:postgresql://localhost:5433/postgres

The examples above are bash style. Equivalent forms for the shell that starts the app / tests:

    # PowerShell
    $env:DB_URL="jdbc:postgresql://localhost:5433/spenticals_0.0.1"
    $env:SPENTICALS_TEST_PG_URL="jdbc:postgresql://localhost:5433/postgres"
    $env:SPENTICALS_TEST_REQUIRE_PG="true"
    $env:SERVER_PORT="8082"
    $env:SPENTICALS_STORES_TYPE="memory"

    :: cmd.exe
    set DB_URL=jdbc:postgresql://localhost:5433/spenticals_0.0.1
    set SPENTICALS_TEST_PG_URL=jdbc:postgresql://localhost:5433/postgres
    set SPENTICALS_TEST_REQUIRE_PG=true
    set SERVER_PORT=8082
    set SPENTICALS_STORES_TYPE=memory

(bash: `export DB_URL=...`). Variables set this way last for that terminal session only; `docker compose` reads `DB_PORT`
etc. from the root `.env` or from the shell the same way.

Compose uses fixed container names (`spenticals-postgres`, `spenticals-redis`), so a second stack started with another
project name (`docker compose -p other up`) conflicts with the first; stop one stack or remove the names first.

Similarly, if something else uses 8080 set `SERVER_PORT` (e.g. `SERVER_PORT=8082`) for the app and point the Flutter app
at it (`--dart-define=API_BASE_URL=http://localhost:8082`).

## Run the backend
The `local` profile (default) already points at those defaults (`application-local.yml`: `DB_URL`,
`DB_USERNAME`, `DB_PASSWORD`; Redis `REDIS_HOST`/`REDIS_PORT`/`REDIS_PASSWORD` in `application.yml`).

    cd backend && mvn spring-boot:run

OTPs, OTP attempt counters, reset/verification tokens and refresh sessions are stored in Redis (`spenticals.stores.type=redis`, the default in every profile, including `local`).
No Redis available? Run with `SPENTICALS_STORES_TYPE=memory` (single instance, state lost on restart; never use outside local dev).

### Redis notes
- After `docker compose up -d` Redis needs roughly 10-15 s to report `healthy`; wait for it before starting the app.
- `REDIS_PASSWORD` must be identical for compose and for the app (empty by default on both sides).
- Redis data persists across `docker compose down` (named volume + AOF). Only `docker compose down -v` clears it (OTPs,
  reset tokens and refresh sessions included).
- If Redis is down, endpoints that need it (OTP send/verify, register/login/refresh/logout, password reset) return
  **503** with a generic message. This is intentional (no silent fallback to memory). Exceptions by design:
  `/auth/password/forgot` still returns its generic 200 (no enumeration oracle; the reset token is simply not issued) and
  a login with a wrong password is a plain 401 (it fails before any Redis access). The app needs no restart and
  recovers on its own once Redis is reachable again: measured at roughly 6-22 s after Redis was back (3.5 min outage)
  and allow up to about 30-60 s as a worst case because of the Redis client's reconnect backoff.
- Health: with `stores.type=redis`, `/actuator/health` includes a Redis check and goes **DOWN (503)** while Redis is down,
  but `/actuator/health/liveness` and `/actuator/health/readiness` stay UP (they do not depend on Redis). With
  `SPENTICALS_STORES_TYPE=memory` the Redis health check is disabled, so `/actuator/health` is UP without a Redis.

### What is stored in Redis (keys and values)
Keys: `spenticals:vc:<type>:<sha256>` (OTP, reset, verification, attempts), `spenticals:refresh:<sha256>` (refresh sessions) and `spenticals:refresh-user:<sha256(userId)>` (per-user session index). The part after the
type (destination or token) is SHA-256 hashed, so raw tokens, emails and phone numbers never appear as key names.
Values:

| Entry | Value |
|---|---|
| `otp` | HMAC-SHA256 (key derived from the JWT secret) over `(destination, code)` — never the 6 digits. Compared in constant time. Changing `JWT_SECRET` invalidates outstanding OTPs (10 min TTL). |
| `otp-attempts` | integer counter, bound to one OTP (the key includes its digest), created on the first attempt with a ~10 min TTL. A resend or a success starts a fresh counter for the new OTP; the old one is never reset, it just expires. It survives a lockout until its TTL and can count past the limit (every over-limit attempt is rejected without comparing; the OTP is not deleted by it). |
| `reset` | the user id (UUID), not the email |
| `refresh` | `expiresAtEpoch\|userId`, not the email. A per-user index `spenticals:refresh-user:<sha256(userId)>` (set of token hashes, one per login, TTL = the MAXIMUM of its sessions' TTLs, never shortened by a newer, shorter session) lets a successful password reset revoke ALL of the user's refresh sessions in one atomic Lua script; create is atomic too. |
| `otp-verified` | the verified destination (email/phone) — the only place a destination is stored, because the token must later prove *which* destination was verified |

TTLs are enforced by Redis. Single-use secrets (OTP, reset token, refresh token) are consumed atomically (`GETDEL`), so
concurrent use succeeds exactly once; OTP attempts are counted atomically *before* the guess is compared.

Upgrading from an older build: values written in the previous format (plaintext OTP, email in `reset`, `epoch|userId|email` in
`refresh`) are rejected fail-closed (400 for OTP/reset, 401 for refresh). TTLs are short for OTP/reset, but **existing refresh
sessions are invalidated on deploy: users log in again**.

### Dev codes (local profile only)
With `EXPOSE_DEV_CODES=true` (the `local` default) `/auth/otp/send` returns `devOtp` and `/auth/password/forgot` returns
`devResetToken` — and the latter only for existing, active accounts. That makes account existence observable **in the local
profile only**; it is a known, accepted limitation of the dev convenience. It defaults to `false` everywhere else; never
enable it outside local development.

### Known behaviours and limitations
- A successful password reset revokes all **refresh** sessions, but access JWTs that were already issued (default 15 min,
  `JWT_ACCESS_TOKEN_TTL_MINUTES`) stay valid until they expire; there is no access-token denylist.
- Unauthenticated requests to unknown routes or wrong methods return 401 (everything is "authenticated by default"); the
  real 404/405/400/415/500 are only visible to authenticated callers.
- A request URL with invalid percent-encoding (e.g. `GET /api/v1/%zz`) is rejected by Tomcat itself with its own HTML
  400 page before Spring sees it, so that one response is not in the JSON `ApiResponse` shape. Known limitation.
- **Reset vs. in-flight login:** a login that verified the old password just before a password reset committed can still
  create a refresh session right after the reset's revoke ran (measured 18 of 951 in-flight logins in a stress run). Such a
  session belongs to a request that started before the reset; it is not an old session surviving the revoke. Together with
  the access-JWT note above this is accepted behaviour.
- **Wrong-type Redis index key** (`spenticals:refresh-user:*` holding something other than a set, e.g. manual tampering):
  creating a session (login/register/refresh) and password reset answer a generic **503** JSON and write/delete nothing
  (the Lua scripts check the key type first, so there is no orphan token key); the error is logged once at ERROR with the
  hashed key name. Rotation (refresh) ignores the broken index; logout answers 503 after deleting the token itself, so a
  retried logout is a 200. Password reset consumes its single-use reset token FIRST (atomic, so concurrent use of one token
  gives exactly one success). If the session store then fails (Redis connection/timeout/system error, or the corrupted
  index) the transaction rolls the password change back, the reset token is RESTORED with its remaining lifetime
  (best effort) and the request answers 503; after the store is repaired the same token works once. A concurrent second
  request in that short window may see "invalid token" (accepted).
- **Standalone Redis is assumed.** The revoke-all script builds the token keys it deletes from a key prefix at run time
  (they are not declared in `KEYS`), so it is not Redis-Cluster-safe; Cluster would need hash-tagged keys (e.g. `{userId}`
  in both the index and the token keys). The same note is in the script's source comment.
- **Names:** `fullName` must contain at least one visible character (Unicode-aware: NBSP, em space, zero-width space,
  BOM, ... do not count) on register and on `PUT /users/me`; it is trimmed of Unicode whitespace/invisible edge
  characters before it is stored. The 100-character limit is checked on the submitted text *before* trimming (stricter,
  simpler, and a name cannot be smuggled in by padding).
- **Flyway** logs a warning when the database is PostgreSQL 18 ("newer than tested"). Accepted: the migrations run fine
  on 16.4 and 18; the warning disappears when Flyway is upgraded.

- **BE-025:** Token revocation uses a Lua script that touches two keys (the token key and the per-user index). This is
  atomic on a single Redis (the supported topology). It is NOT Redis-Cluster-safe, because the keys can hash to different
  slots. If clustering is ever needed, the keys must share a hash tag (for example `{userId}`) and this script must be
  revisited (module 17).
- **BE-027:** A malformed percent-encoding in the URL path (for example `/api/v1/%zz`) is rejected by the embedded Tomcat
  before Spring sees it, so the 400 response is Tomcat's HTML page rather than the ApiResponse JSON. The app never sends
  such URLs.
- **BE-028:** Password reset revokes all refresh sessions, but (1) a login that had already verified the old password just
  before the reset can still complete and create a session (measured 18 of 951 in-flight logins), and (2) an access JWT
  issued before the reset stays valid until it expires (default 15 minutes, `JWT_ACCESS_TOKEN_TTL_MINUTES`). Accepted:
  access tokens are stateless by design. If instant invalidation is ever required, add a per-user `tokenVersion` claim
  checked by `JwtAuthenticationFilter`.
- **BE-030:** Flyway logs a warning when the database is newer than the PostgreSQL version it was tested with (the
  developer's native PG 18). The supported local version is PostgreSQL 16 (docker compose). The warning is harmless;
  upgrade Flyway when the target PG version moves.
- **BE-045:** Access tokens are stateless JWTs. If an account is deactivated or banned after a token was issued, endpoints
  that do not load the user row keep accepting that token until it expires (default 15 minutes,
  `JWT_ACCESS_TOKEN_TTL_MINUTES`). Refresh and login refuse inactive accounts immediately, so the exposure is bounded by
  the access-token lifetime. Instant invalidation requires a per-user `tokenVersion` claim checked on each request
  (planned with account administration). `/users/me` loads the row and answers 401 for a non-active account. Whoever adds
  account deactivation must also revoke that user's refresh sessions (`RefreshTokenStore.revokeAllForUser`).

- **Phone numbers (INT-010/011):** one shared rule for register, `PUT /users/me`, login-by-phone and OTP/forgot destinations:
  separators (spaces, dashes, parentheses, dots) are stripped and the result must be E.164 (`+` and 8 to 15 ASCII digits) or a
  10-digit mobile number starting 6-9, which becomes `+91XXXXXXXXXX`; anything else (letters, Unicode digits, other
  lengths) is a 400. The canonical form is stored, a duplicate after normalisation (or a race on the unique index) is a 409,
  and an empty phone on update clears it. Phones stored before this rule (only spaces removed) are still found: login looks up
  the canonical form first and then the exact string the user typed (spaces removed).
- **Login timing (BE-070):** a failing login does exactly one BCrypt compare for every outcome: unknown, inactive, hash-less,
  control-character and wrong-password cases compare against a dummy hash made with the real encoder, so the work per
  request does not reveal whether an account exists (covered by a call-count test, not wall-clock timing).

- **Duplicate phone numbers** answer 409 "A user with this phone number already exists" on register and `PUT /users/me`,
  at the same disclosure level as the existing duplicate-email 409 (accepted trade-off).
- **Deployment checklist (module 17):** behind a reverse proxy `server.forward-headers-strategy` must be set; otherwise every
  user shares the proxy's address and therefore one per-IP login lockout counter (100 failures per 15 minutes).

### OTP resend cooldown and login lockout
| Setting (env) | Default | Meaning |
|---|---|---|
| `spenticals.security.otp-resend-cooldown-seconds` (`OTP_RESEND_COOLDOWN_SECONDS`) | 30 | minimum seconds between `POST /auth/otp/send` for one destination; `0` disables; must be 0..600 |
| `...login-throttle.enabled` (`LOGIN_THROTTLE_ENABLED`) | true | failed-login lockout on/off |
| `...login-throttle.window-minutes` (`LOGIN_WINDOW_MINUTES`) | 15 | fixed window of the three counters |
| `...login-throttle.max-failures-per-identifier-ip` (`LOGIN_MAX_FAILURES`) | 10 | failures per username + client IP |
| `...login-throttle.max-failures-per-identifier` (`LOGIN_MAX_FAILURES_IDENTIFIER`) | 50 | failures per username (any IP) |
| `...login-throttle.max-failures-per-ip` (`LOGIN_MAX_FAILURES_IP`) | 100 | failures per client IP (any username) |

Blocked requests answer **429** with a `Retry-After` header and the usual `ApiResponse` error body. The OTP cooldown never
looks up accounts (a 429 is identical for every destination) and a blocked request leaves the pending OTP valid;
`forgot-password` is deliberately not covered (a 429 there would reveal which accounts exist). The login lock is checked
before the password (a correct password during a lockout is refused too), wrong/unknown/inactive users are counted
identically, a success resets only the username+IP counter, and the lock ends with the window (no permanent lock). The
client IP is `request.getRemoteAddr()`; behind a reverse proxy set `server.forward-headers-strategy` (the app never parses
`X-Forwarded-For` by hand), otherwise every user looks like the proxy. The general request rate limiter
(`rate-limiter.*`, 17-lite) limits `POST /auth/**` per IP and writes per user and per IP (429 + `Retry-After`, Redis-backed; see `docs/ops/RELEASE_CHECKLIST.md` for the settings). Security events are written to `security_audit_event` (V7). OpenAPI/Swagger (`/v3/api-docs`, `/swagger-ui.html`) is on in the `local` profile and off elsewhere unless `SWAGGER_ENABLED=true`.

CORS exposes the `Authorization` and `Retry-After` response headers to browsers (configured in `SecurityConfig`); web clients need `Retry-After` to show the login-lockout and OTP-resend countdowns.

### Groups: join rate limit
Joining a group with an invite code (`POST /groups/join`) is limited per authenticated user and per client IP (every attempt counts, fixed window, same Redis/memory store as the login lockout; `GROUP_JOIN_THROTTLE_ENABLED`, `GROUP_JOIN_WINDOW_MINUTES` 15, `GROUP_JOIN_MAX_PER_USER` 10, `GROUP_JOIN_MAX_PER_IP` 30). Blocked requests answer 429 with `Retry-After`. Details of the Groups API: `docs/groups/GROUPS_API.md`. Migration V3 gives every existing user a PERSONAL group.

## Schema / Flyway
On first start against the empty database, Flyway runs `V1__baseline_schema.sql` then later migrations;
Hibernate only validates (`ddl-auto=validate`). See `DB_MIGRATIONS.md`.

## Reset the database
    docker compose down -v   # removes containers AND volumes (all data lost, Redis too)
    docker compose up -d

## Tests
    cd backend && mvn -q test
DB-backed tests (`ScratchDb`) connect to the maintenance DB `jdbc:postgresql://localhost:5432/postgres` as
`postgres`/`root`, create throw-away `spenticals_tester_*` databases and drop them; they never touch `spenticals_0.0.1`.
Override with `SPENTICALS_TEST_PG_URL` (server URL incl. `/postgres`), `SPENTICALS_TEST_PG_USER`,
`SPENTICALS_TEST_PG_PASSWORD`. **WARNING:** without `SPENTICALS_TEST_PG_URL` the tests use whatever Postgres listens on 5432
(a native install, not necessarily the compose one) — set it if you moved compose to `DB_PORT=5433`.

By default these tests are *skipped* when Postgres is unreachable. Set `SPENTICALS_TEST_REQUIRE_PG=true` (or pass
`-Dspenticals.test.requirePg=true`) to make an unreachable Postgres a hard failure instead; CI must set it, and so should
you before trusting a green local run.

**Real-Redis script tests** (`RedisScriptsRealRedisTest`) run the actual Lua scripts (refresh create/revoke-all, OTP
attempts counter, compare-and-delete) against a real Redis, because the in-test fake only text-matches script commands:

| Variable | Meaning |
|---|---|
| `SPENTICALS_TEST_REDIS_URL` | Redis to use, default `redis://localhost:6379` (optionally `redis://:password@host:port`) |
| `SPENTICALS_TEST_REQUIRE_REDIS=true` (or `-Dspenticals.test.requireRedis=true`) | an unreachable Redis fails the run instead of skipping these tests (CI should set it) |

Every key is created under a random per-run prefix (or derived from random tokens/user ids) and only those keys are
deleted afterwards; the tests never run FLUSHDB/FLUSHALL, so a shared dev Redis is safe. Example with a throw-away
container: `docker run -d -p 6390:6379 redis:7.4-alpine`, then set `SPENTICALS_TEST_REDIS_URL=redis://localhost:6390`.

## Flutter app -> backend
`AppConfig` picks the default `API_BASE_URL` per platform: Android -> `http://10.0.2.2:8080` (emulator host alias),
everything else (iOS simulator, desktop, web) -> `http://localhost:8080`. `--dart-define=API_BASE_URL=...` always wins:

    flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8080
A physical device needs your machine's LAN IP, and the backend CORS/bind settings may need adjusting.
