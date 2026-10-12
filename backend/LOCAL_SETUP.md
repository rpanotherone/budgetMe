# Local setup

## Prerequisites
- JDK 21, Maven, Docker with Compose v2 (`docker compose`), Flutter SDK (for the app).

## Start infrastructure
From the repo root:

    docker compose up -d
    docker compose ps        # both services should be "healthy"

Starts Postgres 16 (`127.0.0.1:5432`) and Redis 7 (`127.0.0.1:6379`), localhost-only, with named volumes
`postgres_data` / `redis_data`. Dev-only credentials default to the `local` profile values
(DB `budgetMe_0.0.1`, user `postgres`, password `root`; Redis no password). Override with `DB_NAME`,
`DB_USERNAME`, `DB_PASSWORD`, `DB_PORT`, `REDIS_PORT`, `REDIS_PASSWORD` in a root `.env` (git-ignored); if you
change them, give the app matching values: `DB_USERNAME`, `DB_PASSWORD`, `REDIS_PORT`, `REDIS_PASSWORD`, and a full
`DB_URL` (e.g. `jdbc:postgresql://localhost:<DB_PORT>/<DB_NAME>`) — `DB_PORT`/`DB_NAME` are compose-only, the app does not read them (see `backend/.env.example`).

## Run the backend
The `local` profile (default) already points at those defaults (`application-local.yml`: `DB_URL`,
`DB_USERNAME`, `DB_PASSWORD`; Redis `REDIS_HOST`/`REDIS_PORT`/`REDIS_PASSWORD` in `application.yml`).

    cd backend && mvn spring-boot:run

OTPs, OTP attempt counters, reset/verification tokens and refresh sessions are stored in Redis (`budgetme.stores.type=redis`, the default in every profile, including `local`). If Redis is down, auth endpoints return 503 (no silent fallback).
No Redis available? Run with `BUDGETME_STORES_TYPE=memory` (single instance, state lost on restart; never use outside local dev).
Keys: `budgetme:vc:<type>:<sha256>` (OTP, reset, verification, attempts) and `budgetme:refresh:<sha256>`; tokens and destinations are hashed, TTLs are enforced by Redis.

## Schema / Flyway
On first start against the empty database, Flyway runs `V1__baseline_schema.sql` then later migrations;
Hibernate only validates (`ddl-auto=validate`). See `DB_MIGRATIONS.md`.

## Reset the database
    docker compose down -v   # removes containers AND volumes (all data lost)
    docker compose up -d

## Tests
    cd backend && mvn -q test
DB-backed tests (`ScratchDb`) connect to the maintenance DB `jdbc:postgresql://localhost:5432/postgres` as
`postgres`/`root` (the compose Postgres works as-is), create throw-away `budgetme_tester_*` databases and drop them;
they never touch `budgetMe_0.0.1`. Override with `BUDGETME_TEST_PG_URL` (server URL incl. `/postgres`),
`BUDGETME_TEST_PG_USER`, `BUDGETME_TEST_PG_PASSWORD` (needed if you changed `DB_PORT`/credentials). They are skipped
when that server is unreachable.

## Flutter app -> backend
`AppConfig` picks the default `API_BASE_URL` per platform: Android -> `http://10.0.2.2:8080` (emulator host alias),
everything else (iOS simulator, desktop, web) -> `http://localhost:8080`. `--dart-define=API_BASE_URL=...` always wins:

    flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8080
A physical device needs your machine's LAN IP, and the backend CORS/bind settings may need adjusting.
