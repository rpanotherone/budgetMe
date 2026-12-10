# Release checklist (MVP, 17-lite)

Scope: the minimum to ship the backend and web app safely. Coverage gates, load testing and a hardening review stay in phase 2 (module 17 full).

## 1. Before the release
- [ ] CI is green on the release commit (`.github/workflows/ci.yml`): backend `mvn test` with Postgres and Redis (`SPENTICALS_TEST_REQUIRE_PG=true`, `SPENTICALS_TEST_REQUIRE_REDIS=true`, so nothing is silently skipped), backend Docker image builds, Flutter `analyze`, `test`, `build web`.
- [ ] New Flyway migrations are the next free V number, never edit an applied one (see `backend/DB_MIGRATIONS.md`). Current head: V13 (`receipts`). `spenticals.audit.retention-days` (default 365, 0 keeps all) sets how long security audit rows stay.
- [ ] Take a database backup (section 4) before deploying a release that contains a migration.
- [ ] `SPRING_PROFILES_ACTIVE=prod`. The app refuses to start when a required variable is blank or the JWT secret is weak (startup message names the variable).
- [ ] `EXPOSE_DEV_CODES` is `false` (or unset): OTP and reset codes must never be returned by the API.
- [ ] `SWAGGER_ENABLED` is unset or `false` in production (the OpenAPI JSON and Swagger UI are then not served at all). Enable it only on a private/staging environment.
- [ ] `SPENTICALS_STORES_TYPE` is `redis` (the default). `memory` is single-instance development only.
- [ ] If the API sits behind a reverse proxy: the rate limiter and the audit log use the TCP peer address (`getRemoteAddr()`), which would be the proxy. Configure `server.forward-headers-strategy` for your proxy first (and only trust a proxy you control), otherwise every client shares one IP budget.

## 2. Environment variables
Required outside the `local` profile:

| Variable | Meaning |
|----------|---------|
| `DB_URL` | JDBC URL, e.g. `jdbc:postgresql://host:5432/spenticals` |
| `DB_USERNAME`, `DB_PASSWORD` | Database login |
| `JWT_SECRET` | At least 32 random characters, not the dev value |
| `CORS_ALLOWED_ORIGINS` | Comma-separated explicit origins of the web app |

Common optional settings (defaults in `application.yml`):

| Variable | Default | Meaning |
|----------|---------|---------|
| `SPRING_PROFILES_ACTIVE` | `local` (image: `prod`) | Profile |
| `SERVER_PORT` | `8080` | Port |
| `REDIS_HOST`, `REDIS_PORT`, `REDIS_PASSWORD` | `localhost`, `6379`, empty | Redis (sessions, OTP, throttles, rate limiter) |
| `SPENTICALS_STORES_TYPE` | `redis` | `redis` or `memory` (dev only) |
| `DB_POOL_MAX_SIZE`, `DB_POOL_MIN_IDLE`, `DB_CONNECTION_TIMEOUT_MS`, `DB_SCHEMA` | 10, 2, 30000, `public` | Connection pool and schema |
| `JWT_ISSUER`, `JWT_ACCESS_TOKEN_TTL_MINUTES`, `JWT_REFRESH_TOKEN_TTL_DAYS` | `spenticals`, 15, 30 | Tokens |
| `RATE_LIMITER_ENABLED` | `true` | General request limiter on/off |
| `RATE_LIMITER_WINDOW_SECONDS` | `60` | Fixed window length |
| `RATE_LIMITER_AUTH_PER_IP` | `30` | `POST /auth/**` requests per IP per window |
| `RATE_LIMITER_REQUESTS_PER_MINUTE` | `120` | Write requests per user per window |
| `RATE_LIMITER_WRITE_PER_IP` | `600` | Write requests per IP per window |
| `LOGIN_THROTTLE_*`, `GROUP_JOIN_*`, `OTP_*` | see `application.yml` | Existing failed-login, group-join and OTP limits |
| `SWAGGER_ENABLED` | `false` (`true` in the `local` profile) | OpenAPI JSON `/v3/api-docs` and Swagger UI `/swagger-ui.html` |

Container image: `docker build -t spenticals-backend backend` (multi-stage, runs as a non-root user, readiness health check on `/actuator/health/readiness`). Compose: `JWT_SECRET=... CORS_ALLOWED_ORIGINS=... docker compose --profile app up --build` starts the API next to Postgres and Redis; a plain `docker compose up` still starts only Postgres and Redis.

## 3. Abuse protection and audit (what is on)
- Rate limiting: 429 with `Retry-After` and the usual `{success:false, message, data:null}` body. Auth endpoints per IP; writes per user and per IP. Counters live in Redis (fixed window). If Redis is down, auth requests get 503 (fail closed, as the auth endpoints already do) and the write limit is skipped with a warning (fail open).
- Audit trail: table `security_audit_event` (login success/failure, logout, password reset, group join/leave/member removal/role change/delete). It holds ids and the client IP only, never an e-mail, phone, password or token. A failed audit write is logged and never fails the request. Retention is not automated yet: delete old rows by `created_at` according to your policy (for example `delete from security_audit_event where created_at < now() - interval '180 days'`).
- Example review query: `select event_type, outcome, user_id, ip_address, created_at from security_audit_event where created_at > now() - interval '1 day' order by created_at desc;`

## 4. Backup and restore (PostgreSQL)
Redis holds only short-lived state (sessions, OTP, counters). Losing it signs everyone out; it is not a system of record and needs no backup. The database is the only thing to back up.

Backup (custom format, compressed, consistent snapshot, safe while the app runs):
```
pg_dump --format=custom --no-owner --file spenticals_$(date +%F_%H%M).dump "$DB_URL_WITHOUT_JDBC_PREFIX"
# e.g. pg_dump -h host -U user -d spenticals -Fc -f spenticals_2026-12-01.dump
```
Restore into an EMPTY database (never over live data), then start the app so Flyway checks the schema version:
```
createdb -h host -U user spenticals_restore
pg_restore --no-owner --dbname spenticals_restore --exit-on-error spenticals_2026-12-01.dump
```
- Schedule at least a daily backup, keep copies off the database host, and keep the backup taken just before each migration release.
- A backup that was never restored is not a backup: restore it into a scratch database once per release and run `select count(*) from users;` plus start the app against it.
- With a managed Postgres, prefer its point-in-time recovery and still keep a periodic `pg_dump`.
- Rolling back a release that ran a migration means restoring the pre-release backup (migrations are forward-only).

## 5. Error monitoring hook
Every unexpected error (HTTP 500) goes through `com.spenticals.common.monitoring.ErrorReporter` (`report(Throwable, "METHOD /path")`). The default writes one log line `unexpected_error type=... route=...` (logger `spenticals.error-report`, no message, no stack, no body) which any log shipper can alert on. Stack traces still go to the normal application log.

To use Sentry (or any tracker) without changing the code base: add the vendor dependency in your deployment build and define one bean:
```java
@Bean
ErrorReporter sentryReporter() {
    return (error, route) -> io.sentry.Sentry.captureException(error);
}
```
The default backs off automatically (`@ConditionalOnMissingBean`). Keep payloads free of request bodies, headers, tokens and e-mail addresses.

## 6. After the release
- [ ] `GET /actuator/health` is `UP` (database and Redis), `/actuator/health/readiness` is `UP`.
- [ ] Smoke test: register, login, create a group, add an expense, logout.
- [ ] `select count(*) from security_audit_event;` grows after the smoke test.
- [ ] Watch the `unexpected_error` log line and the 429 rate for the first hour.
- [ ] Record the release (commit, image tag, migration head) in `PROGRESS_TRACKER.md`.

## 7. Known gaps (phase 2, module 17 full)
Coverage gates, load testing, a hardening review, audit-log retention job and an admin view of the audit trail, distributed tracing/metrics export, automated backup job, a dependency/CVE scan in CI.

## 6. Store release with offline and online profiles (0.3.0)
- [ ] Server deployed over HTTPS with the production settings in sections 1 and 2; `verified-email` left at its default (on), `EXPOSE_DEV_CODES=false`.
- [ ] Email provider sends real codes from `support@spenticals.com` (a mailbox you own); register, reset and delete-account tested end to end.
- [ ] Repository variable `API_BASE_URL` set to the server's `https://` address before running `build-apps.yml` (an unset value leaves online profiles without a server).
- [ ] On a real Android and iOS phone: create an offline profile, add data, "Go online", check totals match; create an online profile; sign in again after closing the app; delete an account; airplane mode shows "No connection" and offline profiles still open.
- [ ] Privacy policy hosted from `docs/legal/privacy-policy.html` at the URL given in the store forms; store data-safety and privacy-label answers match it (email, name and budget data collected for online profiles; account deletion available in the app).
- [ ] Backend `mvn test` (941) and Flutter `analyze` and `test` (2050) green on the release commit.

## 7. Notifications and offline use (0.6.0)
- [ ] Server migration V14 applied.
- [ ] Push: `PUSH_PROVIDER=fcm` and `FIREBASE_CREDENTIALS_PATH` on the server; the five `FIREBASE_*` repository variables set before building; for iPhone, an APNs key in Firebase, the Push Notifications capability and a signed build.
- [ ] E-mail alerts: switch on for a test account and check one arrives.
- [ ] On a real phone: open an online profile, turn on airplane mode, add an expense, reconnect, check it appears once.
- [ ] Republish the privacy policy and update the store data-safety answers (device identifiers for push).
