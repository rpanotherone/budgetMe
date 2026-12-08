# Spenticals: full-scale deployment and sync plan

Written 2026-12-03. Goal: a person installs the app, uses it fully offline on their phone, and **when they go online
the app signs in to a Spenticals cloud account and syncs their data** (backup in the cloud, a second phone, a new phone
after a loss). This document covers the cloud, the sync feature, the release path and the order of work.

Items marked **DECISION** need an answer from the owner before the step that depends on them.

> **Changed 2026-12-09:** profiles are now either offline or online, and online profiles are server-only. See
> `PROFILE_MODES_PLAN.md`. The sync design below (sections 3.2 to 3.5, and the sync phases in section 6) is no longer
> planned. Sections 4 (cloud) and 5 (store release) still apply.

## 1. Where we are today

| Area | State |
|------|-------|
| Phone app (Android, iOS) | Local-first: every profile has its own SQLite file; PIN lock; backup/restore to a file; MVP screens (Budget, Add expense, Activity, Home, Categories) work offline. Built by GitHub Actions on `app-*` tags (Android APK works; iOS is unsigned). |
| Backend (Spring Boot, Postgres, Redis) | Complete for the MVP modules: auth, groups, categories, plans/budgets, transactions, home dashboard. Rate limiting, audit log, Swagger, Dockerfile, compose, CI, release checklist, backup/restore notes. **Never deployed anywhere** beyond a developer laptop. |
| Sync | Only the groundwork: every local row carries `id` (client UUID), `version`, `dirty`, `deleted_at` (tombstone), and a `change_log` table records each write. The backend has an unused `sync_log` table, a `sync_version` column reserved on transactions, and an empty `sync` package. Nothing sends or receives data yet. |
| Accounts | The phone app has no account: a local profile is a name + PIN. The backend has full email/OTP accounts. They are not connected. |

So the work is: **(A) put the backend on the internet properly, (B) build the sync protocol on both sides, (C) connect
phone profiles to accounts, (D) harden, (E) ship through the stores.**

## 2. Principles (these shape every decision below)

1. **Offline first, always.** The app never waits for the network to do anything. Sync happens in the background and
   a failed sync never blocks the user.
2. **The phone database stays the working copy; the cloud is the shared copy.** Both sides keep the same rules
   (the backend services are the specification the local repositories already follow).
3. **Nothing is ever lost silently.** Deletes are tombstones, conflicts have a written rule, and anything the server
   rejects is shown to the user instead of dropped.
4. **Safe to repeat.** Every sync call can be sent twice (flaky network) with the same result (idempotent).
5. **Sync is opt-in.** Without an account the app keeps working exactly as today.

## 3. Sync design

### 3.1 What syncs
Categories (custom ones and per-group overrides/hides), plans, budget allocations, transactions. Local-only and never
synced: `local_meta`, PIN hashes, theme and other device settings. The 72 default system categories already exist on
the server with the same stable ids (`md5('budgetme.category.<key>')`), so only the user's own changes travel.

### 3.2 Identity: connecting a profile to an account
- **First time online:** *Profile > Cloud sync > Connect*. The user signs in or registers (the existing email +
  password + OTP flows). Access and refresh tokens are stored per profile in the secure store (never in the SQLite
  file, never in a backup file).
- **The PIN stays a device lock.** The account password protects the cloud copy. They are different things and the UI
  says so.
- **Id mapping at connect time (one-off local migration, in a transaction):**
  - the server already created this account's personal group at registration; the phone **adopts the server's group
    id** and rewrites `group_id` on every local row;
  - the local profile id used as `user_id` / creator is rewritten to the account's user id;
  - a *restore on a new phone* skips this: it connects, then pulls everything (section 3.5).
- A profile connects to exactly one account; disconnecting keeps the local data and stops syncing.

### 3.3 Protocol (HTTPS, JSON, tokens as today)
Two batch endpoints, so one sync is a handful of requests, and the existing write limit (120 per user per minute) is
not an issue.

`POST /sync/push`
```
{ "deviceId": "<uuid per install>", "groupId": "...",
  "changes": [ { "entity": "transaction|category|categorySetting|plan|allocation",
                 "id": "<client uuid>", "op": "upsert|delete",
                 "baseVersion": 3,            // the version this device last saw (0 for new)
                 "data": { ...fields... } } ] }   // max 200 changes per call
-> { "applied":   [ { "id", "version" } ],
     "idRemaps":  [ { "entity", "from", "to" } ],       // see conflicts
     "rejected":  [ { "id", "code", "message" } ],      // validation or permission, shown to the user
     "serverCursor": 18452 }
```
`GET /sync/pull?groupId=...&since=<cursor>&limit=500`
```
-> { "changes": [ { "entity", "id", "op", "version", "data" } ], "serverCursor": 18991, "hasMore": false }
```
- **Cursor:** a monotonically increasing `server_seq` stamped on every row by the server on each write (one sequence
  per database). Pull returns rows with `server_seq > since`, ordered. This is simpler and safer than comparing
  timestamps across phones with wrong clocks.
- **Idempotency:** a repeated push with the same ids and versions returns the same result and writes nothing twice.
- **Order inside one push** is dependency order (categories, plans, allocations, transactions) so references resolve.
- **Validation:** the server applies the same service rules as the normal REST API (amount limits, category type
  match, one active plan per month, allocation sum within the plan total). A change that breaks a rule is `rejected`,
  not half-applied, and nothing else in the batch is affected.
- **Tenancy:** only groups the user belongs to (same `GroupAccessService` checks, same 404-not-403 rule).
- **Size and cost:** small payloads, gzip on, per-user rate limit on sync, and a server-side cap on rows per call.

### 3.4 Conflicts (the written rule) - DECISION
For the first release the cloud account holds one person's personal group, so true conflicts come from one person
using two phones. Recommended rule, simple and predictable:

| Case | Rule |
|------|------|
| Same record edited on two devices | **Last write wins, field by field is not attempted.** The server keeps the change that reaches it later and the losing device receives the winner on its next pull. The loser's old values are kept in `sync_log` for support. |
| One device edits, another deletes | **Delete wins.** (A deleted transaction reappearing is worse than a lost edit.) |
| Two devices create "the plan for November" | Server keeps the first; the second plan's id is remapped to it (`idRemaps`) and its allocations are merged into the first when the category is not already allocated, otherwise reported as `rejected` with an explanation. |
| Two devices create a category with the same name | Same name and type: remapped to the existing one. |
| Transactions | Never merged: each has its own id, so two phones adding expenses never collide. |
| Clock wrong on a phone | Irrelevant: ordering uses the server sequence, not phone time. |

Alternative to consider later: ask the user on conflict ("keep mine / use cloud"). The placeholder screen already
exists, but it adds UI and rarely triggers for one person, so it is not recommended for the first release.

### 3.5 Client sync engine (phone)
- **Push:** read `change_log` rows with `synced = 0` in order, group by entity, send batches, then mark rows `synced`
  and clear `dirty` using the server's answer (new versions, id remaps applied locally in one transaction).
- **Pull:** call `/sync/pull` with the stored cursor until `hasMore` is false, apply each change in a transaction
  (insert/update/tombstone), then store the new cursor. Rows that are `dirty` locally are not overwritten blindly:
  the conflict rule above is applied.
- **When it runs:** after a local save (debounced about 5 s), when the app opens, when connectivity returns, on pull
  to refresh, and on *Sync now*. Background syncing while the app is closed (WorkManager / iOS background fetch) is a
  later enhancement, not release 1.
- **Failure handling:** exponential backoff with jitter; a 401 triggers a token refresh then one retry; a refresh
  failure moves the status to "Sign in again" without touching local data; repeated rejection of one change surfaces
  in the Sync screen instead of looping.
- **First sync (large history):** paged, resumable, with a progress indicator; safe to kill mid-way.
- **Sync screen (replaces the placeholder):** status (Synced / Syncing / Offline / Sign in again), last sync time,
  pending change count, rejected items with a reason, *Sync now*, *Disconnect*.
- **Data safety:** before the very first push and before applying a large pull, the app writes an automatic local
  backup (the backup feature already exists).

### 3.6 Backend changes
- **Migration V8 (forward-only):** `server_seq` (bigserial-backed, per row) and `updated_at` on the four synced tables,
  an index on `(group_id, server_seq)`, `deleted_at` kept as the tombstone, and `device_id` on the existing
  `sync_log`. Backfill `server_seq` for existing rows in creation order.
- **Accept client-supplied ids** for create (today the server generates them) with a uniqueness check, so a retried
  push cannot duplicate a record. Existing REST endpoints keep working.
- **Sync service** (the empty `sync` package): push/pull controllers, a per-entity applier that calls the existing
  services so rules cannot drift, conflict handling from 3.4, and `sync_log` entries for conflicts and remaps.
- **Rate limit class** for `/sync/**` with its own budget; a body-size cap; audit events for connect and disconnect.
- **Tests:** unit tests per entity, an idempotency test (same push twice), a two-device convergence test (random
  operations on two simulated devices must converge to the same state), a rule-violation test per entity, tenancy
  tests (cannot push into another user's group), and a migration test from V7.

### 3.7 Phone changes
Account connect and disconnect screens, the id-mapping migration, a token store per profile, the sync engine and its
database cursor/device-id storage, the real Sync screen, connectivity detection (`connectivity_plus`), and a
"connected" indicator in Profile. Backup files never contain tokens.

## 4. Cloud deployment

### 4.1 Environments
| Environment | Purpose | Data |
|-------------|---------|------|
| local | developer laptop, `docker compose up` | throwaway |
| staging | every `main`/release candidate; the testing phones point here | test accounts only, reset when needed |
| production | real users | backed up, never reset |

### 4.2 Hosting - DECISION
The backend is a container (already has a Dockerfile with a health check) plus Postgres 16 and Redis 7.

| Option | What it is | Fits when | Watch out for |
|--------|-----------|-----------|---------------|
| **A. One small cloud VM with Docker Compose** + Caddy (automatic HTTPS) | You rent one server; compose runs api, Postgres, Redis, Caddy | Cheapest, simplest, full control; fine for the first thousands of users | You own OS updates, backups, restarts and monitoring |
| **B. Container platform + managed Postgres/Redis** (e.g. Render, Fly.io, Railway, or a cloud provider's equivalent) | Push the image; the platform runs it; databases are managed with automatic backups | Least operations work; scales by clicking | Higher monthly cost, vendor lock-in is small (it is a standard container) |
| **C. Big-cloud managed stack** (AWS/GCP/Azure) | Container service + managed database + cache + load balancer | Large scale or company compliance needs | Most setup and cost; not justified yet |

**Recommendation: start with B** (managed Postgres with point-in-time recovery matters more than saving a few
dollars: the cloud copy is the user's insurance). Move to A or C later without code changes. Region: India (user
base and data-residency expectations).

### 4.3 What must exist for production (from `docs/ops/RELEASE_CHECKLIST.md`, now with owners)
- A **domain** and HTTPS only (certificate automatic). `api.<domain>` for the app, optional status page.
- **Secrets** in the platform's secret store, never in git: `DB_URL`, `DB_USERNAME`, `DB_PASSWORD`, `JWT_SECRET`
  (32+ random characters), `CORS_ALLOWED_ORIGINS`, Redis credentials. `SPRING_PROFILES_ACTIVE=prod`,
  `EXPOSE_DEV_CODES=false`, `SWAGGER_ENABLED=false` (the app refuses to start otherwise).
- **Reverse proxy settings:** configure `server.forward-headers-strategy` and trust only our proxy, or every user
  shares one rate-limit bucket and the audit log shows the proxy's address (a documented checklist item).
- **Email/SMS provider** for OTP and password reset (today codes only appear in dev). Needs an account and a sender
  domain (SPF/DKIM) - **DECISION: which provider and monthly cap**.
- **Backups:** daily database backup plus point-in-time recovery, copies kept off the host, and a *restore drill* before
  launch (restore into a scratch database, start the app against it).
- **Monitoring and alerts:** uptime check on `/actuator/health/readiness`, error reporting through the existing
  `ErrorReporter` hook (Sentry or similar), alerts on 5xx rate, p95 latency, database connections, disk, and the 429
  rate. Log retention and a rule for the audit table (the checklist notes retention is not automated yet).
- **Capacity basics:** connection pool sized to the plan, Redis memory limit, `docker`/container restart policy, and
  zero-downtime deploys (start new, wait for readiness, switch).

### 4.4 CI/CD
- Keep the existing CI (backend tests with Postgres and Redis, Docker build, Flutter analyze/tests/web build).
- **Deploy workflow:** on a version tag `server-x.y.z`: build the image, push to a container registry, run the
  Flyway migration (the app does this at start; always take a database snapshot first), deploy to staging, run a
  smoke test (register, log in, create group, add expense, sync round trip), then a **manual approval** gate before
  production.
- **Rollback:** previous image tag redeploys in minutes; migrations are forward-only, so any release that changes the
  schema ships with a restore-from-snapshot rollback note and prefers additive migrations.
- **Mobile builds:** the existing `app-*` workflow, extended with signing (section 5) and a version/build number
  derived from the tag.

### 4.5 Security and privacy checklist before real users
- Dependency and image vulnerability scan in CI; secrets scan; least-privilege database user (no superuser).
- HTTPS everywhere, HSTS, tight CORS, no debug endpoints, Swagger off, rate limits verified behind the proxy.
- A **privacy policy** and terms (what is stored, where, how to delete it) - required by both stores - and an
  **account and data deletion** path (the backlog item G-5 becomes mandatory: store policies require in-app account
  deletion).
- The PIN and the unencrypted local database are documented as device-level protection only; plan **database
  encryption (SQLCipher)** before storing sensitive data for a wide audience.
- A pre-launch review of the auth flows (OTP, reset, lockout) and a basic penetration check of `/sync/**`.

## 5. Releasing the apps

| Step | Android | iOS |
|------|---------|-----|
| Identity | Replace `com.spenticals.app` with your id, e.g. `com.<yourname>.spenticals` - **DECISION** (cannot be changed after the first store release) | same bundle id |
| Account | Google Play Console (one-time fee) | Apple Developer Program (yearly fee) - **DECISION: create the account** |
| Signing | Create an upload key (kept offline and in the CI secret store); Play App Signing holds the real key | Distribution certificate + provisioning profile + App Store Connect API key stored as CI secrets |
| CI output | Signed `.aab` (store) and `.apk` (testers) | Signed `.ipa`, uploaded to TestFlight by the workflow |
| Testing tracks | Internal testing (up to 100 testers, minutes to publish), then closed, then open | TestFlight internal, then external testers |
| Store listing | Screenshots, description, privacy policy URL, data-safety form, content rating | Screenshots, privacy "nutrition label", review notes with a demo account |
| Rollout | Staged: 5%, 25%, 100% with a halt option | Phased release over 7 days |
| Versioning | `x.y.z+build`, build number from CI run number; app and server version checks | same |
| Force update | The server returns a minimum supported app version; the app shows an update screen below it (needed because sync protocol changes must not break old apps) | same |

## 6. Order of work, sizes and acceptance

Sizes follow the project scale: S about 1-2 days of agent work, M about 3-5, L a week or more, excluding owner review.

| Phase | Work | Size | Depends on | Done when |
|-------|------|------|-----------|-----------|
| **0. Decisions** | Hosting option, conflict rule, bundle id, Apple/Google accounts, OTP provider and cap, domain | - | owner | every **DECISION** above answered |
| **A. Cloud foundation** | Staging environment, domain and HTTPS, managed Postgres and Redis, secrets, backups with a restore drill, monitoring, deploy workflow with approval gate, smoke test | M | 0 | the app registers and logs in against staging over HTTPS; a failed deploy rolls back; a backup restores |
| **B. Sync backend** | V8 migration, client-supplied ids, push/pull endpoints, appliers, conflict rules, `sync_log`, rate limits, full test set (section 3.6) | L | A can run in parallel | convergence test passes; idempotency and tenancy tests pass; load test of 100 simultaneous syncs stays within budget |
| **C. Sync client** | Account connect/disconnect, id-mapping migration, token store, sync engine, real Sync screen, auto-backup before first sync, connectivity handling | L | B (against staging) | two real phones on one account converge after airplane-mode edits; killing the app mid-sync loses nothing |
| **D. Hardening** | Account and data deletion, SQLCipher, privacy policy and terms, security review, force-update gate, dependency scan, accessibility and small-screen pass (the 320x568 overflow tests), crash reporting in the apps | M | B, C | review findings closed; store data-safety forms answered |
| **E. Store release** | Signing in CI, TestFlight and Play internal testing, store listings, staged rollout | M | D, accounts | testers install from the stores; production smoke test green; staged rollout started |

Phases A and B run in parallel; C starts against staging when B's endpoints stabilise. A realistic calendar with one
team is **6 to 9 weeks** to internal-testing builds (A+B about 3 weeks, C about 3, D about 1.5, E about 1), plus store
review time (days) and any owner-side waits for accounts.

## 7. What the person using the app will see
1. Installs from the store, makes a profile, uses the app offline as today.
2. Profile > *Cloud sync* > *Connect*, signs in or registers, and sees "Syncing..." then "All changes synced".
3. Adds an expense on the train with no signal; it shows "1 change waiting"; when the signal returns it syncs without
   any action.
4. Buys a new phone, installs, signs in, and their budget, categories and history appear.
5. Can disconnect, export a backup, or delete the account and cloud data from the app.

## 8. Risks and how the plan answers them

| Risk | Answer |
|------|--------|
| Sync bugs corrupt or duplicate data | Server-assigned sequence, idempotent push, same rules as the REST services, convergence tests, automatic local backup before the first sync |
| Phone clocks wrong | Ordering never uses phone time |
| Old app versions after a protocol change | Versioned endpoints plus the minimum-version gate |
| Users forget the PIN or lose the phone | The cloud copy restores everything; the PIN cannot be recovered (stated in the UI) |
| One server outage stops the app | The app works offline; sync resumes on its own |
| Cost surprises | Managed-service budget alerts, per-user rate limits, payload caps |
| Store rejection | Privacy policy, in-app account deletion, demo account in review notes, correct data-safety answers |
| Unencrypted local database | Documented now, SQLCipher in phase D |

## 9. Decisions needed from you (summary)
1. **Hosting**: option A, B (recommended) or C.
2. **Conflict rule**: last write wins with delete wins (recommended) or ask the user.
3. **Bundle/app id** (for example `com.<yourname>.spenticals`) and the **domain** for the API.
4. **Apple Developer** and **Google Play** accounts (needed for real iPhone installs and any store release).
5. **OTP/email provider** and a monthly cost cap.
6. Whether release 1 syncs **only the personal group** (recommended: yes) or also shared groups.
