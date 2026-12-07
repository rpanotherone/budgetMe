# Home dashboard API (module 6, backend)

Branch `feature/home-be` (cut from `v_0.0.1`). Base path `/api/v1` (configurable). Same conventions as `docs/plans/PLANS_API.md` and `docs/transactions/TRANSACTIONS_API.md`: `Authorization: Bearer <access token>` (401 otherwise), the usual envelope

    { "success": true|false, "message": "...", "data": ... }      // data is null on failures

IDs are UUIDs (a malformed UUID in the path is `400 Invalid request parameter`). Money is `BigDecimal` with two decimals (JSON numbers like `1500.00`), currency INR.

## Endpoint

| Method and path | Who | Success | Notes |
|---|---|---|---|
| `GET /groups/{gid}/dashboard?month=YYYY-MM` | any member (VIEWER included) | 200 dashboard | `month` optional: default is the current month of the server clock (same `Clock` and rule as `GET /plans/current`); malformed or outside 2020-01..2100-12 is `400 month must look like YYYY-MM (for example 2026-11)` (same validator as Plans). Non-member (unknown, foreign or archived group): `404 Group not found`, identical to a group that never existed. |

One read, no writes. A month without data is a normal 200 with zeros and empty lists.

## Response

```json
{ "month": "2026-11",
  "totals": { "income": 5000.00, "expense": 1800.00, "net": 3200.00 },
  "budget": { "planId": "...", "planName": "November 2026 budget", "totalAmount": 10000.00, "spentAmount": 1800.00,
              "remainingAmount": 8200.00, "percentUsed": 18.00, "status": "OK" },
  "topCategories": [ { "categoryId": "...", "categoryName": "Groceries", "categoryIcon": "shopping_cart", "categoryColor": "#10B981",
                       "spentAmount": 850.00, "allocatedAmount": 1000.00, "percentUsed": 85.00, "alertThresholdPct": 80, "status": "NEARING" } ],
  "recent": [ { ...TransactionResponse as in the Transactions API (category, createdBy {id,name}, canModify, ...)... } ],
  "alerts": [ { "categoryId": "...", "categoryName": "Dining out", "categoryIcon": "...", "categoryColor": "...",
                "spentAmount": 600.00, "allocatedAmount": 500.00, "percentUsed": 120.00, "alertThresholdPct": 90, "status": "OVER" } ] }
```

- **month**: `YYYY-MM` of the month the figures belong to (the default is resolved by the server and echoed back).
- **totals**: sums of the group's live transactions with `txn_date` inside the month (first to last day, inclusive), by type. `net = income - expense` (negative when overspent). All three are `0.00` for an empty month.
- **budget**: from the ACTIVE plan of that month, produced by the existing `BudgetSummaryService` (the Plans summary), not re-implemented: spend is counted by (group, month, category), exactly as `GET /plans/{id}/summary` and `/plans/current`. `percentUsed` is null when the plan total is 0. `status` is the plan-level OK / NEARING / OVER (default threshold 80). **`budget` is `null` when the month has no active plan** (archived plans never count) and `alerts` is then `[]`.
- **topCategories**: up to 5 EXPENSE categories of the month by spend, biggest first (ties: by id). Sub-categories are rolled up into their parent (Milk & dairy counts toward Groceries), so every entry is a top-level category. Transactions without a category are not a category and are skipped here (they are still in `totals` and in `budget.spentAmount`). `categoryName/Icon/Color` are the effective values for the group, as in Categories. `allocatedAmount`, `percentUsed`, `alertThresholdPct`, `status` come from the plan's allocation of that same top-level category and are **`null` when it has no allocation** (also when only one of its sub-categories is budgeted, or when there is no plan). `spentAmount` is always present.
- **recent**: the last 5 live transactions of the group, newest first (`txn_date desc, id desc`, same order as the Activity list), regardless of the selected month, as full `TransactionResponse` objects (category, `createdBy {id, name}` never the e-mail, `canModify` for the caller: ADMIN yes, EDITOR own rows only, VIEWER never).
- **alerts**: allocations of the plan whose status is `NEARING` or `OVER`, `OVER` first, then higher `percentUsed`, then name. Per entry: category (effective name/icon/color), `spentAmount`, `allocatedAmount`, `percentUsed`, `alertThresholdPct` (the allocation's own: 75, 80 or 90), `status`. Spend of a parent allocation includes its sub-categories (same rule as the summary).
- **Soft-deleted rows** are excluded from every block (totals, budget spend, top categories, alerts, recent).

## Errors

| Status | When |
|---|---|
| 400 | malformed `month`, malformed group UUID |
| 401 | no/invalid token |
| 404 | `Group not found` (not a member, unknown or archived group) |

## Implementation notes

- Package `com.spenticals.home` (`controller`, `dto`, `service`). `HomeDashboardServiceImpl` authorises once with `GroupAccessService.requireMember`, then calls the new `BudgetSummaryService.summaryOfMonth(groupId, YearMonth)` (an Optional-returning core extracted from `current`, no access check of its own; `current` now delegates to it, behaviour unchanged), `TransactionQueries.totals/page` and `PlanSpendRepository.spentByCategory`. Roll-up, top 5, alerts and net are computed in memory.
- **Statements (no N+1)**: current user, membership, category scope (2: categories in scope, group overrides), plan, allocations (with category and parent `join fetch`), category overrides (again, inside the summary), two spend aggregates (summary and top categories, same query), totals by type, recent page (category, parent, creator fetched in the same statement). About 11 statements with a plan (the test bounds it at 12), fewer without, whatever the number of categories, allocations or transactions. Verified by a test comparing Hibernate's prepared-statement count for a tiny group and one with 12 categories and 72 transactions (equal, at most 12).
- Two small redundancies are accepted for simplicity and reuse: the category overrides and the month spend aggregate are each read twice (once by the summary service, once for the top categories).

## Notes for the frontend

- Call it once per Home render (and per month switch); `budget == null` means "no plan yet": show the create-plan call to action. Use `topCategories[i].status == null` to hide the progress bar for unbudgeted categories.
- `recent` is not filtered by month on purpose (Home shows the latest activity); use the Transactions list for month views.
- Not built (post-MVP): per-user views, trends/sparklines, savings goals, upcoming recurring items, notification counts.

## Tests

Backend only; Postgres from `ScratchDb` (`SPENTICALS_TEST_REQUIRE_PG=true`), memory stores.

| Class | What |
|---|---|
| `HomeDashboardServiceImplTest` | mocked collaborators: totals and net, empty month, no plan (null budget, no alerts), parent roll-up, uncategorised skipped, top 5 limit and order, allocated figures on top categories, alerts content and order, recent rows and `canModify` for a VIEWER, month default and validation, non-member reads nothing |
| `HomeControllerTest` | standalone MockMvc: envelope and every block, default month, null budget, 400/404 envelopes, malformed group UUID |
| `HomeDashboardE2ETest` (package `com.spenticals.plans`, to reuse `PlansApi`) | real app and Postgres: full dashboard with roll-up, alerts, recent and exclusions (income, other months, soft-deleted); VIEWER read with `canModify=false`; month without plan; archived plan; soft delete removes a row from every block; month default and 400s; cross-tenant 404 identical to a ghost group with no leakage; 401; constant statement count |
| `BudgetSummaryServiceImplTest`, `SummaryControllerTest` | unchanged, still green after the `summaryOfMonth` extraction |
