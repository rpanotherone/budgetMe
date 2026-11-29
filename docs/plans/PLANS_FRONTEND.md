# Plans and Budget frontend (modules 3 and 4, Flutter)

Branch `feature/plans-fe` (cut from `v_0.0.1`, which has Groups, Categories and the Plans/Budgets backend). The contract is `PLANS_API.md`; this note describes how the Flutter code is organised and how Home, Transactions and Reports should read the current plan later. Everything in `docs/POST_MVP_BACKLOG.md` is out of scope. Navigation follows `docs/p0-closure/CTO_DECISION_BUDGET_PLAN_NAV.md` (`/budget-plan` IS the Plans tab).

## Layout

| Path | What |
|---|---|
| `lib/features/budgets/data/plan_models.dart` | `PlanMonth` (year + month, `period`, `label`, previous / next, API range 2020-01..2100-12), `Plan`, `Allocation`, `AllocationList`, `AllocationDraft` (bulk body entry), `CategorySpend` (summary row), `PlanSummary`, `BudgetStatus` (OK / NEARING / OVER), `budgetStatusFor` (the server rule, exact on paise), `PlanKey` and `PlansQuery` (value-equal provider keys). |
| `data/plan_failure.dart` | Sealed `PlanFailure` and `mapPlanError`: 400 validation, 401, 403 forbidden, 404 not found (`isGroupMissing`, `isPlanMissing`, `isNoPlanForMonth`, `isNoPreviousPlan`, `isCategoryMissing`, told apart by the message because the API has no error codes), 409 conflict (server message verbatim), anything else unavailable. `toString()` is the message. |
| `data/plans_repository.dart` | `PlansRepository` interface (list, create incl. `copyFromPrevious`, get, update, archive, restore, delete, allocations, `replaceAllocations` (bulk PUT with `totalAmount`), `upsertAllocation`, `setThreshold`, `deleteAllocation`, `summary`, `current`), `HttpPlansRepository` over the shared authenticated Dio, `plansRepositoryProvider`. |
| `data/mock_plans_repository.dart` | `MockPlansRepository`: in-memory test double with the server rules (roles per group, one active plan per month, total vs allocations, parent/child overlap, archived read only, copy previous month, summary roll-up and exact status, delete with transactions). Used by tests only. |
| `application/plans_providers.dart` | `selectedPlanMonthProvider` / `viewedPlanMonthProvider` (the month on screen, default = clock's current month), `currentPlanProvider(PlanKey)` (autoDispose family: data is null when the month has no plan, i.e. `404 No plan for this month` is an empty state, not an error), `plansListProvider(PlansQuery)`, `refreshPlans(ref)`. |
| `application/plan_draft.dart` | Wizard state (`PlanDraft`, `DraftAllocation`), text validators (`validatePlanTotalText`, `validateAllocationText`, `validatePlanName`), `overlapMessage` (parent / child pre-check with the server sentence). |
| `presentation/pages/budget_plan_page.dart` | The Plans tab page: plan view or wizard, owns the draft, the step and the save. |
| `presentation/widgets/` | `plan_view.dart` (month switcher, header card, rows, empty state), `plan_wizard.dart` (Details, Allocate, Review, allocation editor sheet, category picker), `plan_cards.dart` (`PlanEnvelopeCard`, `UnallocatedCard`, `AllocationLine`, `PlanMonthSwitcher`, ...), `plan_actions.dart` (`reportPlanFailure`, `runPlanAction`). |

Shared code touched outside the feature: `ApiEndpoints` (plan paths), `core/formatting/money.dart` (exact paise helpers, below), `BmEnvelopeRow` (optional `state` and `color`: colour by the server status instead of the built-in 90% rule), `router.dart` (`?step=` instead of `?step=review`).

## Money is integer paise

Totals, sums, percentages and status checks never use double arithmetic. `core/formatting/money.dart` has the helpers: `parsePaise(text)` (exact, max 2 decimals), `paiseFromWire(json)` (JSON number or decimal string to paise; `round()` removes the binary error, exact up to 10 crore), `paiseToWire(paise)` (the JSON number to send, `79999` becomes `799.99`), `formatPaise` (same output rules as `formatInr`), `paiseToInputText`, `percentOf` (half up, integers only). `test/core/formatting/paise_test.dart` proves the round trip for every value up to a lakh, the 10 crore edge and that ten times 0.10 is exactly 1.00. A double only exists at the JSON boundary.

## Which group and which month

The group comes from `currentGroupProvider` (personal group by default, see `CATEGORIES_FRONTEND.md`). The month is `viewedPlanMonthProvider`: the current month of `clockProvider` until the user uses the month switcher, kept in memory only (no new route, no query parameter). The switcher stops at the API range (2020-01 and 2100-12); any other month can have a plan, so past and future months are reachable.

## Screen: Budget plan (`/budget-plan`)

Plan view (default):
- Header: title "Budget Plan", Monthly pill, Reports action, and (ADMIN, EDITOR, plan exists) the "Plan actions" overflow menu: Edit plan, Archive plan, Delete plan.
- Month switcher (Previous month / Next month, 48 px targets) and a caption with the group name and the user's role.
- With a plan: the v2 header card ("October 2026 | Monthly Budget", "N% allocated" = allocated / total half up, bar, "Total envelope", a "Spent X (N% of the total)" line coloured by the plan status, the plan name when it is not the default), the Unallocated card (amber, green at zero, red "Over-allocated by" as before), then one `BmEnvelopeRow` per allocation (category tile, spent / cap, bar coloured OK / NEARING / OVER by the server status and the allocation's own 75 / 80 / 90 threshold) with a status line that does not rely on colour ("Alert at 80%", "Nearing the limit | alert at 80%", "Over by Rs 400 | alert at 75%"), and "Spent outside these categories" when the summary has some. ADMIN and EDITOR get "Edit plan"; a VIEWER gets a read-only note and no actions.
- Without a plan: "No plan for this month" with "Create plan" (ADMIN, EDITOR) and, when the previous month has a plan, "Copy from last month" (one `POST /plans` with `copyFromPrevious: true`; the snackbar says how many allocations were copied and skipped). A VIEWER is told to ask an admin or editor.
- Loading skeleton, error state with Retry (a lost group resets the selection to the personal group), pull to refresh.

Wizard (same page, page state, never a route; `?step=details|allocate|review` mirrors it into history so browser Back steps back):
1. **Details**: month (a stepper while creating, fixed when editing), Total budget (more than 0, at most 10 crore, 2 decimals), Plan name (optional, default "<Month> budget"). Continue first checks that the month has no active plan (the server answer `409 This group already has a plan for this month. Archive it first` is shown before the user fills the next step). Cancel leaves the wizard.
2. **Allocate**: the existing rows; tap a row to edit amount (more than 0, at most 1 crore) and alert threshold (75 / 80 / 90, default 80), or remove it. "Add category" opens a picker of EXPENSE categories from the Categories API (hidden and archived ones are not offered, ones already in the plan are left out). A category that would overlap one in the plan (its parent, or one of its sub-categories) stays visible with the reason and answers with the server sentence when tapped, so the server rarely sees the conflict. Allocations above the total show the red banner and lock Continue; the footer shows Back beside Continue (stacked at large text or narrow width).
3. **Review**: envelope summary and one bar per category with the threshold tick, then "Save plan". Saving is `POST /plans` (only when the plan does not exist yet) followed by ONE bulk `PUT .../allocations` with `totalAmount` and the full list; an edit sends the bulk call and, when the name changed, one `PATCH`. A failed bulk call after a create keeps the plan id, so Save plan retries only the bulk call.

Editing an existing plan opens the same wizard prefilled from the current summary (`PlanDraft.edit`).

CTO navigation rules kept: no top-left Back, the bottom nav on every step, in-page Back keeps the entered values, completed steps in the indicator are tappable, system back on Allocate or Review goes to the previous step and on Details behaves as a tab root, the page scrolls with the footer above the nav.

### Error handling (`reportPlanFailure`)

| Case | Behaviour |
|---|---|
| Load fails (network, 5xx) | Error state with Retry |
| 404 `Group not found` | "That group is no longer available to you."; selection resets to the personal group; a wizard in progress closes |
| 404 `Plan not found` / `No plan for this month` on a write | "That plan no longer exists. The page was refreshed."; a wizard in progress closes |
| 404 `There is no plan for the previous month to copy from` | Snackbar with the server message |
| 403 | Dialog "Not allowed" with the server message and "Your role may have changed."; groups and plans reload; a wizard in progress closes |
| 409 | Dialog "This cannot be done yet" with the server message verbatim (exceeds total, month taken, overlap, delete with transactions); the wizard stays open |
| 400 | Message under the field when it comes from a field, otherwise a snackbar with the server message |

## How Home, Transactions and Reports should read the plan later

1. Take the group from `currentGroupProvider`.
2. Read `currentPlanProvider(PlanKey(group.id, PlanMonth.fromDate(now)))` (or the month on screen). Data is a `PlanSummary` or null for "no plan this month" (show a "Create plan" prompt that goes to `/budget-plan`); loading and error come from the AsyncValue.
3. Use the summary as is: `totalPaise`, `allocatedPaise`, `unallocatedPaise`, `spentPaise`, `remainingPaise`, `percentUsed` (null when the total is 0), `status`, `spentOutsideAllocationsPaise` and `categories` (one `CategorySpend` per allocation with `status` and `alertThresholdPct`). Format with `formatPaise`. Never recompute status from a rounded percent; use `budgetStatusFor` only for local drafts.
4. Home: the "over budget" and "nearing" cards come from `summary.status` and the per-category rows with status NEARING / OVER. Transactions and Add expense: module 5 must store `plan_id` (the plan of the month of `txn_date`) and the category type, then call `refreshPlans(ref)` after a write so the Budget tab and Home reload. The Add expense plan picker should list `plansListProvider(PlansQuery(groupId, month))` instead of `mockPlansFor`.
5. Reports: a month's numbers come from the same summary; trends over several months need a backend endpoint that does not exist yet (post-MVP).

## Tests (`frontend/test`)

`features/budgets/plans_repository_test.dart` (every endpoint, request bodies, decimal wire format, every status mapping, malformed bodies), `core/formatting/paise_test.dart` (decimal math, status boundaries, `PlanMonth`), `features/budgets/budget_plan_test.dart` (every state: loading, empty, error, data, NEARING / OVER rows, VIEWER vs EDITOR / ADMIN, month switcher, create flow, edit flow, copy previous, archive, delete, parent / child pre-checks, 400 / 403 / 404 / 409 messages, CTO navigation rules, layout at 320x568 text 2.0 and 360 wide in both themes), `budget_plan_history_test.dart` (the `?step=` history entries). `test/support/plans_fakes.dart` gives `plansOverrides()` (default: one seeded plan for the month of the test clock); `page_harness` and `ui_harness` include it. The route is in the a11y matrices, the `test/ui` matrices and the goldens (`budget_plan_*`, `dark_budget_plan`).

## Contract notes found while wiring (no backend code changed)

- The 404 kinds (`Group not found`, `Plan not found`, `No plan for this month`, `There is no plan for the previous month to copy from`) differ only by message text; the client reads the leading words. A stable error code would be safer.
- The bulk `PUT` answers the allocation list with the envelope (object), the same shape as `GET .../allocations`, although the table says only "200 list".
- `GET /plans/current` has no `groupId`-level default for "the user's month" other than the server's time zone; the client always sends `month=YYYY-MM` computed from the device clock, so a device and a server in different time zones can disagree around midnight on the 1st.
- There is no endpoint to list plans with their totals per month for a month picker of "months that have a plan"; the switcher therefore allows every month of the supported range, and `plansListProvider` is available for a future history view.
- Restore of an archived plan exists in the API and the repository but has no screen yet (the plan list of archived plans is post-MVP).
