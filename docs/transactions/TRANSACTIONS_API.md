# Transactions API (module 5, backend)

Branch `feature/transactions-be` (cut from `v_0.0.1`). Base path `/api/v1` (configurable). Same conventions as `docs/groups/GROUPS_API.md`, `docs/categories/CATEGORIES_API.md` and `docs/plans/PLANS_API.md`: every endpoint needs `Authorization: Bearer <access token>` (401 otherwise), bodies are JSON in the usual envelope

    { "success": true|false, "message": "...", "data": ... }      // data is null on failures and on void successes

IDs are UUIDs (a malformed UUID in the path or query is `400 Invalid request parameter`). Every endpoint lives under a group: `/groups/{groupId}/transactions...`. Money is `BigDecimal` with two decimals (JSON numbers like `250.50`), currency is INR.

## Concepts

- **One table for income and expense** (owner decision): `transactions.type` is `INCOME` or `EXPENSE`. The category of a transaction must have the same type.
- **Tenancy.** Every row has `group_id` (NOT NULL, FK). All access goes through `GroupAccessService`; the repositories extend `Repository` (no `findById`), so a transaction is only loadable through a query that names the caller's group. A non-member (unknown, foreign, archived group) gets the same `404 Group not found` as for a group that never existed. A transaction id of another group, or of a deleted row, is `404 Transaction not found`.
- **Shared budget visibility.** Every member (also VIEWER) sees all transactions of the group. Each one carries `createdBy: {id, name}` (display name only, never the e-mail).
- **Roles.** Create: ADMIN, EDITOR. Edit/delete: ADMIN any row; EDITOR only rows they created (`403 You can only change your own transactions`). VIEWER: reads only, every write is `403`. Writes lock the group row (`SELECT ... FOR UPDATE`, like Categories and Plans). `canModify` in every response tells the client whether PATCH/DELETE would be allowed for the caller.
- **Plan link (`planId`).** For an EXPENSE the server links the transaction to the group's ACTIVE (not archived) plan of the month of `txnDate`, or leaves it null. The client never sends `planId` (ignored if sent). INCOME is never linked. On PATCH the link is recomputed ONLY when `txnDate` changes (an amount edit keeps the link, even if the plan was archived meanwhile). A plan created or restored later does NOT pick up old transactions (out of scope, see "Known gap" below).
- **Soft delete.** `DELETE` sets `deleted_at` and `deleted_by`; the row stays in the table. Deleted rows are excluded from get, list, totals, the summary endpoint and the plan summary spend (`PlanSpendRepository.spentByCategory` has `deleted_at is null`, backlog item B-7). A second delete is `404`. Restore is out of scope. Deleted rows still reference their plan and category, so `Plan delete` ("has transactions, archive it instead") and `Category delete` ("in use") keep blocking, deliberately.
- **Optimistic concurrency.** A new column `transactions.version` (bigint, starts at 0, +1 on every real change, JPA `@Version`) is used; `sync_version` stays reserved for the offline sync module (13). `PATCH` must carry the `version` the client read; a mismatch is `409 This transaction was changed by someone else. Reload it and try again`. Writes of one group are serialised by the group lock, so of two parallel PATCHes with the same version exactly one wins (also guarded by `@Version` itself).
- **Reserved fields.** `receiptUrl`, `isRecurring`/`recurring`, `recurrenceRule`, `syncDeviceId`, `syncVersion` (and `planId`, `groupId`, `userId`) are ignored when sent on create/update and are never validated. Responses show `receiptUrl: null`, `recurring: false`, `recurrenceRule: null` (modules 8, 10, 13 own them). The Activity tags "Receipt" and "Recurring" are therefore not derivable yet; "Verified" has no backing field in the MVP.

## Endpoints

| Method and path | Who | Success | Notes |
|---|---|---|---|
| `POST /groups/{gid}/transactions` | ADMIN, EDITOR | 201 transaction | body `{type, amount, categoryId, txnDate, description?}` |
| `GET /groups/{gid}/transactions` | any member | 200 page | filters and paging below |
| `GET /groups/{gid}/transactions/summary?from=&to=` | any member | 200 summary | both dates required, inclusive |
| `GET /groups/{gid}/transactions/{id}` | any member | 200 transaction | |
| `PATCH /groups/{gid}/transactions/{id}` | ADMIN any, EDITOR own | 200 transaction | body `{version, amount?, categoryId?, txnDate?, description?, type?}` |
| `DELETE /groups/{gid}/transactions/{id}` | ADMIN any, EDITOR own | 200 | soft delete; second call 404 |

### Create

```json
{ "type": "EXPENSE", "amount": 250.50, "categoryId": "...", "txnDate": "2026-11-10", "description": "Weekly vegetables" }
```

### Transaction response

```json
{ "id": "...", "groupId": "...", "planId": "...", "type": "EXPENSE", "amount": 250.50, "txnDate": "2026-11-10",
  "description": "Weekly vegetables", "categoryId": "...", "parentCategoryId": null,
  "categoryName": "Groceries", "categoryIcon": "shopping_cart", "categoryColor": "#10B981",
  "createdBy": { "id": "...", "name": "Asha" }, "canModify": true, "version": 0,
  "createdAt": "...", "updatedAt": "...", "receiptUrl": null, "recurring": false, "recurrenceRule": null }
```

`categoryName/Icon/Color` are the EFFECTIVE values for the group (`CategoryMapper.effectiveName/Icon/Color`, same as Categories and Plans). A legacy row without category shows `categoryName: "Uncategorised"`.

### PATCH

Absent or null fields stay unchanged; a blank `description` clears it. At least one field besides `version` (400 `Provide a field to update`). `type` may be sent but cannot change (400 `The type of a transaction cannot be changed. Delete it and add a new one`; the same type is accepted). A category is only validated when it CHANGES (an old row may keep a category that was archived or hidden later; moving a row INTO an archived/hidden category is 409). Order of checks: group (404/403) -> transaction (404) -> ownership (403) -> input (400/404/409 category) -> version (409).

### List

`GET /groups/{gid}/transactions?type=&categoryId=&from=&to=&q=&minAmount=&maxAmount=&createdBy=&page=&size=`

| Parameter | Meaning |
|---|---|
| `type` | `EXPENSE` or `INCOME` (any case), else 400 |
| `categoryId` | a category visible to the group (404 otherwise); a parent includes all its sub-categories, a child only itself; archived/hidden categories can still be filtered |
| `from`, `to` | `YYYY-MM-DD`, both ends inclusive, either optional; `from` after `to` is 400 |
| `q` | text search on `description`: case-insensitive substring, `%`, `_` and `!` are literals (LIKE with escape `!`); trimmed, blank = no filter, max 100 characters and no control characters (400) |
| `minAmount`, `maxAmount` | inclusive, not negative, min not above max (400) |
| `createdBy` | user id of the creator (unknown id simply matches nothing) |
| `page` | 0-based, default 0, max 100000 (400 otherwise) |
| `size` | default 20, 1 to 100 (400 outside; never silently clamped) |

Sort is fixed: `txn_date desc, id desc` (a total order, so pages never overlap or skip, also with many rows on one date).

```json
{ "items": [ ...transaction responses... ], "page": 0, "size": 20, "totalCount": 134, "totalPages": 7, "hasNext": true,
  "totals": { "expense": 35.30, "income": 101.00, "net": 65.70, "count": 5 },
  "dayTotals": [ { "date": "2026-11-10", "expense": 30.30, "income": 100.00, "net": 69.70 } ] }
```

- `totals` cover the WHOLE filtered set (all pages), `net = income - expense`. With `type=EXPENSE` the income is 0.
- `dayTotals` (newest day first) has one entry for every date that appears on the returned page, with that date's FULL totals inside the filters, even when part of the day is on another page. The client groups the items by day and shows `net` in the day header.
- The "Spent / Received strip" of Activity is `totals.expense` / `totals.income`; the filter chips map to `type` (All = no `type`).

### Summary

`GET /groups/{gid}/transactions/summary?from=2026-11-01&to=2026-11-30`

```json
{ "from": "2026-11-01", "to": "2026-11-30",
  "totals": { "expense": 580.50, "income": 5250.00, "net": 4669.50, "count": 6 },
  "categories": [ { "type": "EXPENSE", "categoryId": "...", "parentCategoryId": "...", "categoryName": "Petrol",
                    "categoryIcon": "...", "categoryColor": "#...", "amount": 400.00, "count": 1 } ] }
```

One row per (type, stored category), NOT rolled up (use `parentCategoryId` to group children under parents). Order: expense rows first, largest amount first, then income rows. Names/icons/colours are the group's effective values. Reusable by Home (module 6) and Reports (module 9).

## Rules and validation

| Rule | Behaviour |
|---|---|
| Type | `EXPENSE` or `INCOME` (any case), required: 400 `type must be EXPENSE or INCOME` |
| Amount | more than 0 (400 `amount must be more than 0`), at most 2 decimals (400), at most 100,000,000.00 = 10 crore (400); stored with scale 2; DB check `ck_transactions_amount_positive` (NOT VALID: new/changed rows) |
| Date | required; not before 2000-01-01 and not after (today + 1 year) in the server clock (400) |
| Description | optional; trimmed, NFC, blank = none; max 500 code points (400); no control characters, so no newlines or tabs (400) |
| Category | required on create. 404 `Category not found` (unknown or another group's custom category), 400 wrong type (`An expense needs an EXPENSE category`, `An income needs an INCOME category`), 409 archived, 409 hidden for the group (own flag or the parent's). Same rules as budget allocations (`AllocationMapper.isHidden`, `Category.isArchived`); the scope is loaded by the shared `CategoryScopeLoader` |
| Version | 409 on mismatch (see above) |
| Ownership | EDITOR on someone else's row: 403 |

## Errors

| Status | When |
|---|---|
| 400 | invalid body/query/UUID, amount/date/description/type rules, wrong category type, empty PATCH, missing `version`, type change, bad filter or paging values, missing `from`/`to` on summary |
| 401 | no/invalid token |
| 403 | VIEWER on any write; EDITOR on someone else's transaction |
| 404 | `Group not found`, `Transaction not found` (also deleted rows and other groups' ids), `Category not found` |
| 409 | archived or hidden category, version mismatch (stale PATCH or lost race) |

## Database (migration V6)

- New columns: `group_id uuid NOT NULL REFERENCES groups`, `deleted_at timestamptz`, `deleted_by uuid REFERENCES users`, `version bigint NOT NULL DEFAULT 0`, `created_at`/`updated_at timestamptz NOT NULL DEFAULT now()`.
- Backfill of existing rows: group of the row's plan; a row without plan: the user's personal group, then the lowest-id group the user belongs to. A row that still has no group makes the migration FAIL with a clear message (nothing deleted or guessed; transaction rolls back, database stays at V5). The application never wrote transactions before this module, so there should be none.
- `ck_transactions_amount_positive` (NOT VALID).
- Partial indexes on live rows: `idx_transactions_group_date_id (group_id, txn_date DESC, id DESC) WHERE deleted_at IS NULL` (list order), `idx_transactions_group_user`, `idx_transactions_group_category`. The V1 `idx_transactions_plan_txn_date` still serves the plan summary.
- Statements per list page: current user, membership, category scope (2), totals (1 grouped), page (1, category, parent and creator fetched in the same statement: no N+1), day totals (1, only when the page is not empty).

## Module 4 (plan summary) interplay and known gap

The plan summary counts spend by `plan_id` AND `txn_date` inside the plan period, now also `deleted_at is null` (behaviour otherwise unchanged). Gaps that follow from "link at write time" (module 4 deliberately NOT changed):

1. Transactions dated in a month BEFORE that month's plan exists keep `plan_id = null` and are never counted when the plan is created later (also not after restoring an archived plan whose transactions were created while another plan or none was active).
2. Archive plan A, create plan B for the same month: old expenses stay linked to A, so B shows 0 spent until new expenses arrive.
3. Spend is therefore not "by (group, month, category)". Counting by `group_id`, month of `txn_date` and category would remove all three gaps and would make `plan_id` unnecessary for spend; it needs an index such as `(group_id, txn_date)` (already present as a partial index) and a change in `PlanSpendRepository` (owner decision, post-MVP backlog candidate).

## Tests

Backend only; Postgres from `ScratchDb` (`BUDGETME_TEST_REQUIRE_PG=true`), memory stores.

| Class | What |
|---|---|
| `TransactionValidatorTest` | amount, date (leap day, boundaries), description, search pattern escaping, ranges, paging |
| `TransactionServiceImplTest` | every rule with mocked repositories: create, plan link, category rules, roles and ownership, version, race, type change, partial update, relink only on date change, soft delete, list filter building, totals, empty and beyond-last pages, summary order |
| `TransactionControllerTest` | status codes, validation, envelope, ignored reserved fields, parameter parsing, routing of `summary` (standalone MockMvc) |
| `TransactionsApiE2ETest` | every endpoint on the real app and Postgres: create/validation/category rules, plan link, each filter and combinations, wildcard escaping, boundary dates and amounts, stable paging with 23 rows on one date, whole-set totals and day totals, patch/version, roles, soft delete, summary |
| `TransactionsCrossTenantE2ETest` | outsider gets the identical 404 as for a ghost group on every endpoint and changes nothing; ids and categories of group A under group B are 404; lists and summaries contain only the caller's group |
| `TransactionsConcurrencyE2ETest` | parallel PATCHes with one version (exactly one 200), many writers, delete vs update, parallel deletes (one 200), parallel creates |
| `TransactionsPlanSpendE2ETest` | plan summary spend after create, edit, date move and soft delete; plan delete still blocked by deleted rows |
| `TransactionsV6MigrationTest` | V6 on top of V1-V5 with rows (backfill paths), NOT NULL, new columns, failure and rollback for an unassignable row, constraints |
