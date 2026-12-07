# Plans and Budget allocations API (modules 3 and 4, backend)

Branch `feature/plans-be` (cut from `v_0.0.1`). Base path `/api/v1` (configurable). Same conventions as `docs/groups/GROUPS_API.md` and `docs/categories/CATEGORIES_API.md`: every endpoint needs `Authorization: Bearer <access token>` (401 otherwise), bodies are JSON in the usual envelope

    { "success": true|false, "message": "...", "data": ... }      // data is null on failures and on void successes

IDs are UUIDs; a malformed UUID in the path is `400 Invalid request parameter`. Every endpoint lives under a group: `/groups/{groupId}/plans...`. Money is always `BigDecimal` with two decimals (JSON numbers like `1500.00`), never a floating point value. Currency is `INR` only.

## Concepts

- **A plan is the budget of one month of one group** (tenant). MVP: only `MONTHLY` plans exist in the API (the DB enum keeps `YEARLY`/`CUSTOM`, but the API answers 400 `Only MONTHLY plans are supported`). The client sends `year` + `month`; the server computes `startDate` (first day) and `endDate` (last day, leap years included). `period` in responses is `YYYY-MM`.
- **One ACTIVE plan per group per month.** A second create for the same month is `409`. Archiving a plan frees its month (a new plan may then be created; restoring the old one is `409` while the month is taken). Database safety net: partial unique index `uq_plans_group_month_active (group_id, start_date) WHERE period_type = 'MONTHLY' AND archived_at IS NULL`.
- **Envelope.** `totalAmount` (`plans.total_amount`, default 0, max 10 crore = 100,000,000.00) is the total of the month. `allocatedAmount` = sum of its allocations, `unallocatedAmount = totalAmount - allocatedAmount`. Allocations may add up to at most the total (`409` otherwise); the total cannot be lowered below what is allocated (`409`).
- **Allocations: one per (plan, category).** `amount` > 0, at most 2 decimals, at most 1 crore (10,000,000.00). `alertThresholdPct` is 75, 80 or 90; absent/null means the default 80 (responses always show the effective value). Safety net: unique index `uq_budget_allocations_plan_category` plus check constraints for amount and threshold. `period_start`/`period_end` of the row are copied from the plan.
- **Which categories can be budgeted.** Only EXPENSE categories (400 otherwise), in scope of the plan's group (system default, or the group's own custom category; anything else is `404 Category not found`, also another group's custom id). A category that is archived, or hidden for the group (own flag, or its parent is hidden), cannot get a NEW allocation (`409`); a category that already has an allocation in the plan keeps it and may still be edited (also through the bulk replace), so hiding or archiving a category never breaks an existing plan.
- **Parents and children (MVP decision).** Both top-level (parent) and sub-category (leaf) categories can be budgeted. To avoid counting the same spending twice, a parent and one of its children can never both have an allocation in the same plan (`409 'Groceries' and its sub-category 'Milk & dairy' cannot both have an allocation in the same plan. Keep only one of them`), in either order, also inside one bulk replace. Two different children of one parent are fine. Spending of a sub-category counts toward an allocation on its parent (see Summary).
- **Roles and tenancy.** Same `GroupAccessService` as Groups and Categories. Reads (list, get, allocations list, summary, current): any member. Writes (create, patch, archive, restore, delete, every allocation write): ADMIN and EDITOR; VIEWER gets `403`. A non-member (unknown, foreign or archived group) gets the same `404 Group not found` as for a group that never existed. A plan id of another group is `404 Plan not found`; an allocation that does not exist is `404 Allocation not found`. Write transactions lock the group row (`SELECT ... FOR UPDATE`) like Groups and Categories, so two parallel allocation writes that together would exceed the total can never both succeed (exactly one wins).
- **Archived plans** are read-only: every write (patch, allocation writes, bulk replace) is `409 ... Restore it`. Archive and restore are idempotent (200).
- **Delete** removes the plan and its allocations, but only while no transaction row references the plan (`409 This plan has transactions and cannot be deleted. Archive it instead`). Module 5 fills `transactions`; until then every plan can be deleted. A plan referenced by investments or loans is `409` too.

## Endpoints

| Method and path | Who | Success | Notes |
|---|---|---|---|
| `GET /groups/{gid}/plans?month=YYYY-MM&includeArchived=` | any member | 200 list | newest month first, active before archived within a month; `month` filter optional (400 `month must look like YYYY-MM` when malformed or outside 2020-01..2100-12); `includeArchived` default `false`. One extra query gives every plan's allocation count and sum. |
| `POST /groups/{gid}/plans` | ADMIN, EDITOR | 201 plan | body `{year, month, totalAmount?, name?, currency?, periodType?, copyFromPrevious?}` |
| `GET /groups/{gid}/plans/{planId}` | any member | 200 plan | |
| `PATCH /groups/{gid}/plans/{planId}` | ADMIN, EDITOR | 200 plan | body `{name?, totalAmount?}`, at least one (400 otherwise) |
| `POST /groups/{gid}/plans/{planId}/archive` | ADMIN, EDITOR | 200 plan | idempotent |
| `POST /groups/{gid}/plans/{planId}/restore` | ADMIN, EDITOR | 200 plan | idempotent; 409 when the month has another active plan |
| `DELETE /groups/{gid}/plans/{planId}` | ADMIN, EDITOR | 200 | 409 when transactions exist |
| `GET /groups/{gid}/plans/{planId}/allocations` | any member | 200 list | largest allocation first, with the envelope |
| `PUT /groups/{gid}/plans/{planId}/allocations` | ADMIN, EDITOR | 200 list | **bulk replace**: body `{allocations: [{categoryId, amount, alertThresholdPct?}], totalAmount?}`. Atomic (all or nothing). The list is the complete new set (missing categories are removed, `[]` clears all). Optional `totalAmount` changes the plan total in the same transaction and is what the sum is checked against. Max 200 entries; a duplicate category is 400. |
| `PUT /groups/{gid}/plans/{planId}/allocations/{categoryId}` | ADMIN, EDITOR | 201 first time, 200 afterwards | upsert one allocation, body `{amount, alertThresholdPct?}`; a null/absent threshold resets to the default |
| `PATCH /groups/{gid}/plans/{planId}/allocations/{categoryId}` | ADMIN, EDITOR | 200 allocation | body `{alertThresholdPct}` (required; 75, 80 or 90; send 80 for the default); 404 when the category has no allocation |
| `DELETE /groups/{gid}/plans/{planId}/allocations/{categoryId}` | ADMIN, EDITOR | 200 | 404 when absent |
| `GET /groups/{gid}/plans/{planId}/summary` | any member | 200 summary | see below |
| `GET /groups/{gid}/plans/current?month=YYYY-MM` | any member | 200 summary | summary of the ACTIVE plan of that month (default: current server month, server time zone); `404 No plan for this month` when there is none (archived plans never count) |

### Create

```json
{ "year": 2026, "month": 11, "totalAmount": 50000, "name": "Diwali month", "copyFromPrevious": true }
```

- `name` optional: default `"November 2026 budget"` (built by the server when absent). NameRules (trim, NFC, 1-100 characters, no control characters).
- `totalAmount` optional: default 0 (or the previous plan's total with `copyFromPrevious`). 0 to 100,000,000.00, at most 2 decimals.
- `currency` optional, only `INR`; `periodType` optional, only `MONTHLY`.
- Month range: 2020-01 to 2100-12 (400 otherwise).
- **Copy previous month** (`copyFromPrevious: true`): takes the total (unless `totalAmount` is given) and all allocations (amounts and thresholds) of the ACTIVE plan of the previous calendar month (January copies from December of the year before). Allocations whose category is archived or hidden for the group are skipped. The response carries `copiedAllocations` and `skippedAllocations`. No active previous plan: `404 There is no plan for the previous month to copy from`, nothing is created. An explicit `totalAmount` smaller than the copied allocations: `409`, nothing is created. The source plan is untouched. The whole create is one transaction.

### Plan response

```json
{ "id": "...", "groupId": "...", "name": "November 2026 budget", "currency": "INR", "periodType": "MONTHLY",
  "period": "2026-11", "year": 2026, "month": 11, "startDate": "2026-11-01", "endDate": "2026-11-30",
  "totalAmount": 50000.00, "allocatedAmount": 30000.00, "unallocatedAmount": 20000.00, "allocationCount": 6,
  "archived": false }
```

### Allocation list response

```json
{ "planId": "...", "totalAmount": 50000.00, "allocatedAmount": 30000.00, "unallocatedAmount": 20000.00,
  "allocations": [ { "id": "...", "planId": "...", "categoryId": "...", "parentCategoryId": null,
    "categoryName": "Groceries", "categoryIcon": "shopping_cart", "categoryColor": "#10B981",
    "categoryArchived": false, "categoryHidden": false, "amount": 8000.00, "alertThresholdPct": 80 } ] }
```

`categoryName`, `categoryIcon`, `categoryColor` are the EFFECTIVE values for the group (the group's override of a system category, otherwise the category's own: `CategoryMapper.effectiveName/Icon/Color`, same logic as the Categories API).

## Summary (the numbers of the Budget plan and Home screens)

```json
{ "plan": { ...plan response... },
  "totalAmount": 10000.00, "allocatedAmount": 3800.00, "unallocatedAmount": 6200.00,
  "spentAmount": 3300.00, "remainingAmount": 6700.00, "percentUsed": 33.00, "status": "OK",
  "spentOutsideAllocations": 350.00,
  "categories": [ { "allocationId": "...", "categoryId": "...", "parentCategoryId": null,
    "categoryName": "Groceries", "categoryIcon": "shopping_cart", "categoryColor": "#10B981",
    "allocatedAmount": 1000.00, "spentAmount": 799.99, "remainingAmount": 200.01, "percentUsed": 80.00,
    "alertThresholdPct": 80, "status": "OK" } ] }
```

- **spentAmount** = sum of the group's EXPENSE transactions whose `txn_date` is inside the plan period (first to last day, both inclusive), grouped by category. It is counted by (group, month, category), NOT by the transaction's `plan_id` link: expenses written before the plan existed, or while another plan of that month was archived, count toward the current plan. INCOME rows, soft-deleted rows, other groups' rows and rows dated outside the month are never counted. Transactions without a category count in the total only. No transactions yet: spent is 0.
- **Per category row** (one per allocation, largest allocation first): `spentAmount` counts the category's own expenses plus, for a top-level category, those of its sub-categories (a child allocation counts only its own spending, never the parent's). `remainingAmount = allocated - spent` (negative when over). `percentUsed = spent / allocated * 100`, two decimals, half up. `spentOutsideAllocations` = total spent minus the sum of the rows (categories without an allocation, uncategorised, or a parent's own spending when only a child is budgeted).
- **Status** is compared exactly (never on the rounded percent): `OK` while spent < threshold% of the allocation, `NEARING` from the threshold up to and including 100% (80.00% at threshold 80 is NEARING, 79.99% is OK), `OVER` above 100% (one paisa over is OVER). The threshold is the allocation's own (75, 80, 90; null = 80).
- **Plan level**: `remainingAmount = total - spent`, `percentUsed = spent / total * 100` (**null when the total is 0**), `status` uses the default threshold 80 against the total (total 0 with spending is `OVER`, without `OK`).
- **Query plan assumptions (no N+1).** A summary runs a constant number of statements regardless of allocations or transactions: current user, membership, plan, allocations joined with category and parent (`join fetch`), the group's category overrides (`category_group_settings` of the group), and ONE aggregate over `transactions`: `select category_id, parent_id, sum(amount) ... where group_id = ? and type = 'EXPENSE' and deleted_at is null and txn_date between ? and ? group by category_id, parent_id`. That filter is served by the partial index `idx_transactions_group_date_id (group_id, txn_date DESC, id DESC)` (V6); the join to `categories` is a primary-key lookup per distinct category in the result. Everything else (roll-up, remaining, percent, status) is computed in memory. Verified by a test that compares Hibernate's prepared-statement count for 1 allocation versus 12 allocations with 60 transactions (equal, at most 8). The plans list uses 2 queries for any number of plans (list + one `group by` over allocations).

## Rules and validation

| Rule | Behaviour |
|---|---|
| Name | `NameRules` (trim, NFC, 1-100 chars, no control characters). 400 `name ...` |
| Month | `year` 2020-2100, `month` 1-12 (400 `year and month must be between 2020-01 and 2100-12`); query `month=YYYY-MM` strict (400 `month must look like YYYY-MM (for example 2026-11)`) |
| Period type | only `MONTHLY` (case-insensitive); 400 `Only MONTHLY plans are supported` |
| Currency | only `INR`; 400 `Only INR is supported` |
| Total | 0 to 100,000,000.00 (10 crore), at most 2 decimals, never negative (400) |
| Allocation amount | > 0, at most 2 decimals, at most 10,000,000.00 (1 crore) (400) |
| Threshold | 75, 80 or 90 (400 `alertThresholdPct must be 75, 80 or 90`) |
| Sum vs total | 409 `The allocations (INR X) would be more than the plan total (INR Y). Raise the total or lower an allocation`; equal is allowed |
| Total below allocated | 409 `The plan total (INR X) cannot be less than what is already allocated (INR Y). Lower the allocations first` |
| Month taken | 409 `This group already has a plan for this month. Archive it first` |
| Category | 404 unknown/foreign, 400 income, 409 archived/hidden (new allocation only), 409 parent+child clash |

## Errors

| Status | When |
|---|---|
| 400 | invalid body/query/UUID, month or amount or threshold rules, `periodType` other than MONTHLY, currency other than INR, empty PATCH, duplicate category in a bulk call, income category |
| 401 | no/invalid token |
| 403 | member with role VIEWER on any write |
| 404 | `Group not found` (not a member, unknown or archived group), `Plan not found`, `Category not found`, `Allocation not found`, `No plan for this month`, `There is no plan for the previous month to copy from` |
| 409 | month already has a plan, restore into a taken month, allocations above the total, total below allocated, write on an archived plan, archived/hidden category for a new allocation, parent and child both allocated, delete with transactions |

## Database (migration V5)

- `plans`: `total_amount numeric(15,2) NOT NULL DEFAULT 0` (check `>= 0`), `archived_at timestamptz`, `ck_plans_dates_ordered` (NOT VALID), `uq_plans_group_month_active`, `idx_plans_group_start`.
- `budget_allocations`: `uq_budget_allocations_plan_category`, `ck_budget_allocations_amount_positive` and `ck_budget_allocations_threshold` (both NOT VALID: only new or changed rows are checked).
- Legacy data (the application never created plans or allocations before): older duplicate active plans of one group and start date are archived (the one with the lowest id stays active); duplicate allocations of one plan and category are merged into one row (amounts added up). Applies on top of V1-V4 with data (tested).
- `CategoryRepository.isInUse` already covers `budget_allocations` and `plans.plan_category_id`, so used categories still cannot be hard-deleted (archive instead).

## Notes for the frontend and later modules

- The wizard can save the Allocate step with ONE call: `PUT .../allocations` with `totalAmount` and the full list. Create the plan first (Details step: `POST /plans` with year, month, total).
- Module 5 (transactions) stores `group_id`, `txn_date`, the category and its `type`; the summary reads exactly those columns (`plan_id` is not used for spend) and excludes soft-deleted rows.
- The Home screen can use `GET /plans/current` (404 means "no plan yet").
- Not built (post-MVP): non-monthly plans, other currencies, per-user budgets, rollover of unspent money, plan templates.

## Tests

Backend only; Postgres from `ScratchDb` (`SPENTICALS_TEST_REQUIRE_PG=true`), memory stores.

| Class | What |
|---|---|
| `PlanValidatorTest`, `BudgetValidatorTest`, `BudgetMathTest` | month range, period type, currency, totals, amounts, thresholds, percent rounding, exact status boundaries |
| `PlanServiceImplTest`, `AllocationServiceImplTest`, `BudgetSummaryServiceImplTest` | every rule with mocked repositories: create/copy, update, archive/restore/delete, upsert, bulk, parent/child, hidden/archived, totals, roles, summary roll-up and status |
| `PlanControllerTest`, `AllocationControllerTest`, `SummaryControllerTest` | status codes, validation, envelope, routing of `current` (standalone MockMvc) |
| `PlansApiE2ETest` | every endpoint on the real app and Postgres: create/dates/validation, month uniqueness, archive/restore, list filters, patch, delete with transactions, roles (VIEWER 403, EDITOR ok), allocation rules, bulk atomicity, copy previous month |
| `BudgetSummaryE2ETest` | summary math with real transaction rows (INCOME ignored, other plan ignored, boundary dates, parent roll-up, thresholds exactly at 75/80/90/100, plan-level status, zero total), effective names, current-plan resolution, constant statement count |
| `PlansCrossTenantE2ETest` | outsider gets the identical 404 as for a ghost group on every endpoint and changes nothing; plan ids and category ids of another group are 404; foreign transactions never counted |
| `PlansConcurrencyE2ETest` | two parallel allocations that exceed the total (exactly one wins), many parallel writes, write racing a total reduction, parallel creates of one month, parallel bulk replaces |
| `PlansV5MigrationTest` | V5 on top of V1-V4 with data (duplicates repaired), empty database, every database constraint |
| `FlywayMigrationTest` | updated for V5 |
