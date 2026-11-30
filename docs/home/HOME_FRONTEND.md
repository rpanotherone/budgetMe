# Home frontend (module 6, Flutter)

Branch `feature/home-fe` (cut from the Home backend branch `feature/home-be`, which sits on `v_0.0.1` with Groups, Categories, Plans and the Transactions frontend). The contract is `HOME_API.md` (`GET /groups/{gid}/dashboard?month=YYYY-MM`); this note describes how the Flutter code is organised. Everything in `docs/POST_MVP_BACKLOG.md` is out of scope. Same patterns as `GROUPS_FRONTEND.md`, `CATEGORIES_FRONTEND.md`, `PLANS_FRONTEND.md` and `TRANSACTIONS_FRONTEND.md`.

## Layout (`frontend/lib/features/home`)

| Path | What |
|---|---|
| `data/dashboard_models.dart` | `Dashboard` (month as `PlanMonth`, `totals`, `budget` or null, `topCategories`, `recent`, `alerts`), `DashboardTotals`, `DashboardBudget` (remaining may be negative; `isOver`, `percentLabel`, `fraction`), `DashboardCategory` (used for both top categories and alerts; the budget fields are null for an unbudgeted category, `isBudgeted`, `overByPaise`), `DashboardKey` (group + month, the provider key). Money is integer paise through `paiseFromWire`; `recent` rows are the Transactions `Transaction` model, so the row and the detail sheet are the ones Activity uses. |
| `data/dashboard_failure.dart` | Sealed `DashboardFailure` and `mapDashboardError`: 400 validation, 401, 404 (`isGroupMissing`; the only 404 of this endpoint), anything else unavailable. `toString()` is the message. |
| `data/dashboard_repository.dart` | `DashboardRepository.load(groupId, {month})`, `HttpDashboardRepository` over the shared authenticated Dio, `dashboardRepositoryProvider`. |
| `data/mock_dashboard_repository.dart` | `MockDashboardRepository`: test double that holds no data of its own. It derives the dashboard from the transactions, plans and categories doubles (month totals from `summary`, 5 recent rows from `list`, budget from `current`, top 5 expense categories rolled up into their parent with the plan allocation, NEARING / OVER alerts OVER first). Tests only. |
| `application/dashboard_providers.dart` | `homeMonthProvider` (current month of `clockProvider`; Home has no month switcher), `dashboardProvider(DashboardKey)` (autoDispose family), `refreshDashboard(ref)`. |
| `presentation/pages/home_page.dart` | The Home page. |

Shared code touched: `ApiEndpoints.groupDashboard`; `refreshPlans` (Plans providers) now also calls `refreshDashboard`, and `refreshTransactions` already calls `refreshPlans`, so **every transaction save / edit / delete and every plan change (save, copy, archive, delete) reloads the dashboard**; `AddExpensePage` takes `initialType` and the router reads `?type=income|expense` for `/add-expense`; the router no longer has `?mock=` (the `MockScenario` enum and `money_entry.dart` are deleted, Home was their last user); test harnesses (`page_harness`, `ui_harness`, `bottom_nav_fab_test`) include `homeOverrides()`.

## Which group and month

`currentGroupProvider` (personal group by default). The month is the current month of the app clock, sent explicitly as `?month=YYYY-MM` so the request does not depend on the server clock or time zone. If the user is in no group the groups provider fails with "You are not in any group yet." and Home shows the header plus the same error state as the other modules (Retry reloads the groups).

## Screen (`/home`)

- Header: greeting from the clock, name, notifications and profile buttons. The red unread dot on the bell was a fake number and is removed (notifications are module 7).
- Budget card (from `budget`): "<Month> Budget", the remaining amount as the headline (when over, the over amount in the danger colour), "left of ₹total · ₹spent spent" (or "over ..."), a percent chip ("48% used") and a status chip ("On track", "Nearing limit", "Over budget") coloured by the plan status, and a bar. When the server percent is null (plan total 0) the chip shows 0%.
- No plan (`budget == null`): the card says "No budget plan yet" with a "Create plan" button that opens the Budget tab (`/budget-plan`). A VIEWER gets "There is no budget plan for <Month> yet." and no button.
- Income, Expense and Net cards from `totals` (the old fake "Savings" card is gone; Net is `income - expense`, red when negative, shown with a true minus).
- Quick actions: Expense and Income open `/add-expense?type=expense|income` (the form opens with that type; the preset alone is not an unsaved change). Split and Bills are disabled with a "Coming soon" caption and do nothing (semantics: disabled, "..., coming soon"). A VIEWER sees Expense and Income disabled with "View only".
- Budget alerts (from `alerts`, server order): "Over budget by ₹X" or "N% used (alert at T%)" with "spent of allocated", a tap opens the Budget tab. The whole section is hidden when `alerts` is empty (also whenever there is no plan).
- Top Categories (from `topCategories`, up to 5): glyph from the category icon and colour keys, spent, and for a budgeted category a bar plus "N% of ₹allocated" coloured by status. A category with `status == null` has no bar and says "No budget set". "See all" opens the Budget tab. Empty: "No spending yet".
- Recent Transactions (from `recent`, 5 rows, not filtered by month): title, "Category | Today / Yesterday / 28 Mar 2026" (plus "| by <name>" in non-personal groups), signed amount. A tap opens the same detail sheet as Activity (Edit and Delete only when `canModify`). "See all" opens Activity. Empty: "No transactions yet" with "Add expense" for ADMIN / EDITOR, "Nothing has been added to <group> yet." for a VIEWER. No time of day (the API has dates only).
- The AI Insight card is removed (it was a fixed sentence with invented numbers; the Insights module is post-MVP).
- States: loading skeleton shaped like the page, error with Retry (server or network message), pull to refresh on every state (the scroll view is always scrollable), 404 `Group not found` resets the selection to the personal group with the snack "That group is no longer available to you.". Above 1.3x text or on short screens the whole page scrolls (header included) and the stat cards stack at 1.5x, as before.

## Roles

| Role | Home |
|---|---|
| ADMIN, EDITOR | Everything above; Create plan, Expense, Income, Add expense work. Detail sheet: ADMIN edits any row, EDITOR own rows (`canModify`). |
| VIEWER | Same numbers read only: no Create plan, Expense / Income disabled ("View only"), no Add expense in the empty state, detail sheet without Edit and Delete. |

## Tests (`frontend/test`)

- `features/home/dashboard_repository_test.dart` (18): request path and `month` query (zero padded, optional), exact paise parsing, null budget, unbudgeted category, alerts and exact overspend, over budget, plan total 0, empty month, negative net, malformed bodies, every status mapping.
- `features/home/home_page_test.dart` (36): data, no fake numbers, derived data through the doubles (roll-up, alert order), clock greeting and month, nearing / over / no plan / total 0 / negative net, alerts hidden and NEARING row, navigation (See all, alert row, Create plan), empty month, detail sheet, VIEWER and EDITOR rules, quick actions (type preset, disabled Split and Bills), loading, error + Retry, 404 group lost, no group, pull to refresh, large text, dashboard reload after a delete and after an edit from the Home sheet and after `refreshPlans`.
- `features/transactions/add_expense_preset_test.dart` (4): `initialType`.
- `a11y/home_states_a11y_test.dart`: 12 Home states (data, nearing, over budget, no plan, empty, long names and crore amounts, error, viewer, viewer empty, editor, detail sheet, detail sheet as viewer) at 320x568 @2.0 and 360x740 @1.0 / 1.3 / 2.0 (no overflow), tap targets and labels at 360, plus the loading state at 320x568 @2.0 and 360x740.
- The default `/home` entries of `a11y_baseline`, `overflow_matrix`, `r3_contrast`, `r3_matrix`, `test/ui` and the goldens (`home_390`, `home_1024`, `dark_home`) now render the dashboard derived from the transactions and plan doubles (`homeOverrides()` in `test/support/home_fakes.dart`; `StaticDashboardRepository` and `sampleDashboard` give a hand-built case).

## Contract notes found while wiring (no backend code changed)

- The dashboard has no `canWrite` or role field, so the client uses the group role from the Groups API for the read-only rules; the server is still the authority (a write by a VIEWER is a 403, handled by the existing Transactions and Plans error paths).
- `recent` rows carry the full `TransactionResponse`, which is what lets the Activity detail sheet open from Home with no extra call.
- `percentUsed` is a two-decimal number; Home rounds it for display and draws the bar from paise (`spent / total`), never from the rounded percent.
- A top category without an allocation has `status` null; an alert always has one. Both use one client class, with the budget fields nullable.
- `net` is read from the server, not recomputed, so the card always matches the Activity totals for the month.
- The 404 of this endpoint is only `Group not found`; the client still checks the leading word like the other modules.
- The server default month is not used: the client always sends the month of its own clock. A device whose date is wrong therefore shows the wrong month; this is the same behaviour as the Budget tab.

## Gaps

- Home always shows the current month; there is no month switcher (the API supports it).
- Notifications bell has no count (module 7); Split and Bills are placeholders (module 8); the Insights screen is unreachable from Home now that the AI card is hidden.
- Live check against a running backend is pending (tests use the in-memory doubles and a faked Dio).
