# Local-first data layer (MVP alpha, phase 1)

Branch `feature/local-data`. Decision (owner): the MVP alpha has **no server**. Every device keeps its own SQLite database; a later sync module (module 13) will push to the existing Spring backend, which is not touched. Scope: the **personal group** only, with several **local profiles** per device (2-3 for testing), each with its own PIN and its own database file. Android and iOS; the web build keeps using the HTTP repositories.

> **Update 2026-12-10:** the "no server" decision above is superseded. Profiles are now offline or online (`PROFILE_MODES_PLAN.md`); an offline profile follows this design, an online profile keeps its data on the server and never has a local database. Module 13 (sync) is replaced.

Phase 1 = data layer (repositories, providers, tests). **Phase 2 (done 2026-12-03)** = profile picker, create profile and PIN unlock (`features/local_profiles`, `core/local/local_profile_providers.dart`), lockout after 5 wrong PINs (30 s, doubling, max 15 min, in memory per profile), local sign out, `LocalGroupsRepository` (one personal group, owner is ADMIN), router local mode (`resolveRedirect(localMode: true)`: signed out goes to `/profiles`, no onboarding). In local mode `authSessionControllerProvider` means "a profile is unlocked". Run with `--dart-define=DATA_SOURCE=local`.

## Architecture

```
screens (unchanged)  ->  Riverpod providers  ->  CategoriesRepository / PlansRepository /
                                                  TransactionsRepository / DashboardRepository  (existing interfaces)
                                                    |-- Http*Repository   (DATA_SOURCE=remote, default)
                                                    '-- Local*Repository  (DATA_SOURCE=local)  -> AppDatabase (Drift over SQLite)
```

| Piece | Where |
|---|---|
| Drift tables, `AppDatabase`, seeded default categories | `lib/core/local/db/` (`tables.dart`, `app_database.dart`, `seed_categories.dart`; `*.g.dart` is generated and committed: `dart run build_runner build`) |
| Category view with overrides (port of `CategoryMapper`/`CategoryScopeLoader`) | `lib/core/local/category_scope.dart` |
| Local repositories | `lib/features/{categories,budgets,transactions,home}/data/local_*_repository.dart` |
| Profile registry, PIN hasher, per-profile file opener | `lib/core/local/profiles/` |
| `DATA_SOURCE` switch and the active-session providers | `lib/core/local/local_providers.dart` |

* **Drift over SQLite.** `drift` + `sqlite3` (native library bundled by the sqlite3 package hooks; `sqlite3_flutter_libs` 0.6.0+eol is kept as the owner asked, it is an empty end-of-life stub that depends on `sqlite3`). `NativeDatabase.createInBackground` runs SQLite in a background isolate.
* **One file per profile:** `<app documents>/spenticals/profiles/<profileId>/data.sqlite`. The registry of profiles is a separate small database `<app documents>/spenticals/registry.sqlite`. Isolation is physical: a repository only ever holds one `AppDatabase`.
* **Web.** Only `lib/core/local/profiles/open_database_io.dart` imports `dart:io`, `drift/native.dart` and `path_provider`; it is selected with a conditional export (`dart.library.io`), the stub throws `UnsupportedError`. Everything else imports only `package:drift/drift.dart`, so `flutter build web` still compiles and the default `DATA_SOURCE=remote` never touches SQLite.
* **Switch.** `--dart-define=DATA_SOURCE=local|remote` (default `remote`), read by `dataSourceProvider`. Each of the four `*RepositoryProvider`s returns the HTTP repository or the local one. The local ones read `activeLocalSessionProvider` (profile identity + open `AppDatabase`); with no unlocked profile they throw a `StateError` rather than guess. **In-memory mode for tests:** `AppDatabase(NativeDatabase.memory(), clock: ...)`, helper `test/support/local_db.dart` (`LocalHarness`), activated with `activeLocalSessionProvider.notifier.activate(...)`.
* **Group id.** The screens pass a `groupId` everywhere. Each profile database creates one personal group id on first use (`local_meta.group_id`); every repository answers `Group not found` for any other id, exactly as the backend does for a non-member. Phase 2 must expose this id (`AppDatabase.groupId()`) to the screens in place of the server group id.
* **Roles.** The profile owner is ADMIN: no role checks, every transaction has `canModify = true`, `createdBy` = the profile (id and display name).
* **Clock.** `AppDatabase.clock` is the single source of "now" (timestamps, default `txnDate`, default plan month, year-ahead limit). Production uses `DateTime.now`; tests inject a fixed clock.
* **Atomicity.** Every write runs in `db.transaction`; a failed validation or rule rolls the whole call back (bulk allocation replace, copy previous month).

## Conventions

* **Money = integer paise** (`INTEGER`), never floating point. Percentages: `spent * 100 / base`, two decimals, half up, computed on integers (`localPercent`).
* **Dates** (`txn_date`, `start_date`, `end_date`) are `YYYY-MM-DD` text (sorts and compares correctly). **Timestamps** are epoch milliseconds (UTC).
* **IDs** are client-generated UUID v4. System categories use the backend's stable ids `md5('budgetme.category.<key>')` formatted as a UUID, so they are identical on every device and in the Postgres seed.

## Sync metadata (every synced table)

| Column | Meaning |
|---|---|
| `id` | UUID, client generated |
| `created_at`, `updated_at` | epoch ms |
| `deleted_at` | tombstone; rows are **never physically deleted** (deletes are soft, queries filter `deleted_at IS NULL`) so a future sync can send deletions |
| `version` | starts at 0, +1 on every real change (same contract as `transactions.version` in TRANSACTIONS_API; a no-op update does not bump it) |
| `dirty` | true until the sync module has pushed the row. The seeded system categories start `dirty = false` (identical everywhere) |

Plus the `change_log` table (`seq` autoincrement, `entity`, `entity_id`, `op` = insert / update / delete, `at`, `synced`). Every repository write appends one row in the same transaction. The sync module reads `synced = 0` rows in `seq` order, pushes the entity, then sets `synced = 1` and clears `dirty`.

## Schema

`local_meta(key, value)`: `group_id`. Not synced.

`categories` (sync cols) `group_id` (null = system), `parent_id`, `name`, `icon`, `color`, `is_system`, `type` (EXPENSE/INCOME), `sort_order`, `archived_at`. Seeded with the 72-row default tree of backend migration V4 (21 top-level: 15 expense, 6 income), generated into `seed_categories.dart`.

`category_settings` (sync cols) `group_id`, `category_id`, `display_name`, `icon`, `color`, `hidden`. The group's override of a system category and the hidden flag of any category. A row exists only while it carries something; clearing the last override and unhiding tombstones it. Partial unique index on `category_id`.

`plans` (sync cols) `group_id`, `name`, `currency` (INR), `period_type` (MONTHLY), `start_date`, `end_date`, `total_paise`, `archived_at`. Partial unique index `(group_id, start_date)` where monthly, not archived, not deleted: **one active plan per month**.

`budget_allocations` (sync cols) `plan_id`, `category_id`, `amount_paise`, `alert_threshold_pct` (75/80/90 or null = 80), `period_start`, `period_end`. Partial unique index `(plan_id, category_id)`.

`transactions` (sync cols) `group_id`, `user_id` (profile id), `plan_id`, `category_id`, `type`, `amount_paise`, `txn_date`, `description`. Index `(group_id, txn_date desc, id desc)` for the Activity order.

`change_log` as above.

## Business rules ported (the Java services are the spec)

**Categories** (`CategoryServiceImpl`, CATEGORIES_API.md): two levels, child has the parent's type, sibling names unique (case-insensitive, non-archived, system names included; renaming a system category does not free its original name), system categories only get overrides (`displayName`, `icon`, `color`; blank clears), hide/unhide for any category (a hidden parent hides its children), archive only custom, only when no active children, restore needs a free name and a non-archived parent, an archived category cannot be edited, delete only custom, never used (any transaction, even soft-deleted, or live allocation) and without sub-categories. Name rules: trimmed, 1-100 code points, at most 400 UTF-8 bytes, no control characters. Icon from the 18 allowed keys, colour `#RRGGBB` stored upper-case. Order: system by `sort_order`, then custom by name. Same messages as the backend, mapped to the same `CategoryFailure` subtypes.

**Plans and allocations** (`PlanServiceImpl`, `AllocationServiceImpl`, `BudgetSummaryServiceImpl`, PLANS_API.md): years 2020-2100, default name `"<Month> <year> budget"`, total 0..10 crore, allocation 1 paise..1 crore, one active plan per month (archive frees the month, restore is refused while the month has another active plan), update cannot lower the total below the allocated sum, archived plans are read-only, delete blocked when any transaction ever linked to the plan. Allocations: expense categories only, each category once, **sum <= total**, a parent and its child cannot both be allocated, archived/hidden categories cannot get a NEW allocation (an existing one stays), thresholds 75/80/90 (null resets to 80), bulk replace is atomic and may change the total. **Copy previous month** copies total (unless given) and allocations, skipping archived, hidden and non-expense categories (`copiedAllocations` / `skippedAllocations`); no previous plan is `404 There is no plan for the previous month to copy from`. **Spend** = live EXPENSE transactions of the plan's month per category, **pre-plan expenses included**, soft-deleted excluded, a top-level allocation includes its sub-categories. **Status**: OVER when spent > allocated, NEARING when `spent * 100 >= allocated * threshold` and spent > 0 (up to and including 100%), else OK; plan level uses threshold 80. `current` with no active plan is `PlanNotFoundFailure('No plan for this month')`.

**Transactions** (`TransactionServiceImpl`, TRANSACTIONS_API.md): amount 1 paise..10 crore, `txnDate` default today, not before 2000-01-01 and not more than one year ahead, description trimmed (blank = null, <= 500, no control characters), category must exist, match the type, and be neither archived nor hidden (only checked when it changes on update), expense rows link to the active plan of their month (re-linked only when the date moves), the type cannot change, **optimistic concurrency** (`version` must match, else `409 ... changed by someone else`; check order: not found, input, category, version), soft delete (second delete is 404). Listing: filters type, category (a parent includes its sub-categories), from/to, text search (`LIKE` with escaped wildcards), page 0..100000, size 1..100; order `txn_date desc, id desc`; `totals` over the whole filtered set; `dayTotals` for the days spanned by the page; a page past the end is empty; `summary` per type and category (expense first, biggest first).

**Dashboard** (`HomeDashboardServiceImpl`, HOME_API.md): month totals and net, `budget` from the active plan of the month (null when none), top 5 expense categories rolled up to their top-level parent (ties by id, unbudgeted ones have null allocation fields), alerts (NEARING/OVER, OVER first, then higher percent, then name), recent 5 live transactions of any month, soft-deleted rows excluded everywhere.

## Profiles and PIN

* `ProfileRegistry` (registry database): `create(displayName, pin, avatar?)` (unique display name, case-insensitive; PIN 4-64 characters), `list`, `verifyPin`, `changePin`, `remove`. The registry never stores the PIN.
* **Hash:** PBKDF2-HMAC-SHA256 from the vetted `cryptography` package, 210 000 iterations (OWASP 2023), 16 random salt bytes per hash (`Random.secure`), 256-bit output. Stored as `pbkdf2-sha256$<iterations>$<salt b64>$<hash b64>`; verification re-derives with the stored cost and compares in constant time, so the cost can be raised later without locking users out. Malformed stored values verify as false.
* **Honest limits:** the PIN guards the app UI and the profile list. The database files are plain SQLite in the app sandbox (not encrypted), so a 4-digit PIN cannot protect against someone who copies the files from a rooted or backed-up device. Options for later: SQLCipher with a key kept in `flutter_secure_storage`, a longer password, and exclusion of the profile folder from device backup. Phase 2 must add attempt throttling and lockout in the login controller (the hash is deliberately slow, but there is no counter yet).
* Removing a profile = `ProfileRegistry.remove` + `deleteProfileDatabase(profileId)` (after closing its database).

## Not covered in phase 1

Profile picker, PIN and create-profile screens (phase 2); groups, members, invitations, roles; receipts, recurring items, loans, investments, reports, exports; the sync module itself (only the metadata and change log it will need); NFC normalisation of names (not in core Dart); SQLite `lower()` is ASCII-only, so text search is case-insensitive for ASCII only; encryption at rest.

## Tests

`test/features/local/`: categories (tree, ids, order, uniqueness, depth, overrides, hide, archive/restore, delete rules, sync metadata), plans (create, archive then new plan, restore refusal, pre-plan spend, roll-up, soft-delete exclusion, thresholds and statuses, overflow, parent/child, bulk replace atomicity, copy previous, current), transactions (create rules, default date, plan link, filters, paging, day totals, update and stale version, soft delete, summary), dashboard (totals, budget, top 5, alerts order, recent), profiles (PIN hash, registry, **two-database isolation**, provider switch). Run `flutter test test/features/local`.
