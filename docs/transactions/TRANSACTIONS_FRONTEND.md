# Transactions frontend (module 5, Flutter)

Branch `feature/transactions-fe` (cut from `v_0.0.1`, which has Groups, Categories, Plans and the Transactions backend). The contract is `TRANSACTIONS_API.md`; this note describes how the Flutter code is organised and how Home and Reports should read transactions later. Everything in `docs/POST_MVP_BACKLOG.md` is out of scope. Same patterns as `GROUPS_FRONTEND.md`, `CATEGORIES_FRONTEND.md` and `PLANS_FRONTEND.md`.

## Layout (`frontend/lib/features/transactions`)

| Path | What |
|---|---|
| `data/transaction_models.dart` | `Transaction` (money in integer paise, effective category name / icon / colour, `createdBy`, `canModify`, `version`; the reserved fields `receiptUrl`, `recurring`, `recurrenceRule` are not read), `TransactionTotals`, `DayTotal`, `TransactionPage`, `TransactionSummary` / `CategoryTotal`, `TransactionFilters` (type, category, from, to, trimmed query; value equality, the category name is display only) and `TransactionsQuery` (group + filters, the provider key). `isoDate` / `parseIsoDate` for `YYYY-MM-DD`. Income / expense reuses `CategoryType`. |
| `data/transaction_failure.dart` | Sealed `TransactionFailure` and `mapTransactionError`: 400 validation, 401, 403 forbidden, 404 not found (`isGroupMissing`, `isTransactionMissing`, `isCategoryMissing`, told apart by the leading word because the API has no error codes), 409 conflict (`isStale` = "changed by someone else"; any other 409 is an archived or hidden category), anything else unavailable. `toString()` is the message. |
| `data/transactions_repository.dart` | `TransactionsRepository` interface (list, create, get, update, delete, summary), `HttpTransactionsRepository` over the shared authenticated Dio, `transactionsRepositoryProvider`, `transactionsPageSize` (20). |
| `data/mock_transactions_repository.dart` | `MockTransactionsRepository`: in-memory test double with the server rules (roles per group, EDITOR own rows only, category type / archived / hidden, amount and date limits, sort `date desc, id desc`, filters with parent roll-up, paging, whole-set totals, day totals, soft delete, `version` 409, summary). Shares a `CategoriesRepository` so names and visibility match the Categories screens. Tests only. |
| `data/expense_validation.dart` | Amount and note validators (unchanged: at most 2 decimals, up to 99,999,999.99, note up to 200 characters). |
| `data/money_entry.dart` | Only the MOCK `MoneyEntry` still used by Home. `ExpenseDraft`, `ExpenseDraftSink`, `savedEntriesProvider` and the old mock `transactionsProvider` are gone. |
| `application/transactions_providers.dart` | `activityFiltersProvider` (filters on screen, in memory), `activityListProvider(TransactionsQuery)` (autoDispose family `AsyncNotifier`: page 0 on build, `loadMore()` appends pages and merges `dayTotals`, a failed load-more keeps the rows and sets `loadMoreError`), `refreshTransactions(ref)` (invalidates every list AND `refreshPlans`, so the Budget summary reloads). |
| `presentation/pages/transactions_page.dart` | Activity. |
| `presentation/pages/add_expense_page.dart` | Add expense / income. |
| `presentation/widgets/transaction_sheet.dart` | Detail sheet with Edit and Delete. |
| `presentation/widgets/transaction_actions.dart` | `reportTransactionFailure` (error mapping below) and `showCategoryPicker` (real categories). |

Shared code touched: `ApiEndpoints` (transaction paths), `router.dart` (`/transactions` no longer reads `?mock=`; Home keeps it), test harnesses (`page_harness`, `ui_harness` include `transactionsOverrides()`).

## Which group

`currentGroupProvider` (personal group by default). Activity lists that group; Add expense saves into it and shows "Saving to <group>". There is no group switcher on these screens yet (the Categories screen has one).

## Activity (`/transactions`)

- Header "Activity" with Export and Search actions (Export still goes to the placeholder export page). Under it a search box, the chips All / Expense / Income and a "Filters" chip (badge "Filters · N" for category and date range).
- Totals strip: Spent = `totals.expense`, Received = `totals.income` of the WHOLE filtered set (all pages), exact paise.
- Rows grouped by day in server order. The header is "TODAY · −₹680": the label is relative to the clock, the amount is the `net` of `dayTotals` for that date (the full day inside the filters, even when part of the day is on another page; a date missing from `dayTotals` falls back to the sum of the loaded rows). A row shows the category glyph (colour and icon keys through `CategoryGlyph`), the description (or the category name when there is none), a category pill, "by <name>" in non-personal groups, and the signed amount. No time of day (the API has dates only). No Receipt / Recurring / Verified tags (not derivable).
- Paging: 20 per page. The next page loads when the list scrolls near the end and also through a visible "Load more (N left)" button (needed on short screens and large text, where the whole page scrolls). A failed page shows "Couldn't load more ..." with "Try again" and keeps what is loaded. At the end: "N transactions".
- Pull to refresh (page 0 again). A filter change is a new provider key, so it starts at page 0 with a skeleton.
- Search: debounced 400 ms, trimmed, max 100 characters, control characters not accepted, sent as `q`. Submit applies immediately. A blank search is not sent.
- Filters sheet: category (the real categories, both types unless a type chip is on; both levels selectable; a parent includes its sub-categories on the server), date range (From, To), Apply, "Clear category and dates". An inverted range is blocked in the sheet with the server sentence (the server would answer 400).
- States: loading skeleton, empty ("No transactions yet" with Add expense for ADMIN / EDITOR; a VIEWER gets "Nothing has been added to <group> yet." and no action), no results ("No matches for ..." with Clear filters), error with Retry.
- Tap a row opens the detail sheet. VIEWER, or an EDITOR on someone else's row (`canModify` false): facts and Close only, no Edit or Delete.
- Detail sheet: type, category, date, description, added by. "Edit" switches to a form (amount, category of the same type, date, description; the type cannot change). Only the changed fields are sent, with the `version` read with the row; nothing changed shows "No changes to save." without a call. A blank description clears it. "Delete" asks "Delete this transaction?" first, then soft-deletes. After any successful write: lists and plan summaries are invalidated, the sheet closes, a snack bar confirms.

## Add expense / income (`/add-expense`)

- Type toggle (Expense / Income; switching clears a category of the other type), amount (paise-exact parsing, up to 99,999,999.99), category tiles from `categoryListProvider(CategoriesQuery(groupId, type))` (hidden and archived are not offered; first 7 top-level plus "More" for the full list with sub-categories, shown when there is more to choose), description (single line, control characters filtered), date (default today, picker from 2000-01-01 to today + 1 year; the chosen date is always sent as `txnDate`).
- Save = `POST /groups/{id}/transactions` with `type`, `amount` (JSON number from paise), `categoryId`, `txnDate`, `description`. The client never sends `planId`; the server links the active plan of the month of the date. The old mock "Budget plan" picker and "Dining will be at 86%" line are removed (they were mock numbers).
- On success: `refreshTransactions` (Activity lists and every plan summary, so the Budget tab shows the new spend), snack bar "Expense saved" / "Income saved", `context.go('/transactions')`.
- Recurring and "Add receipt (photo or PDF)" are shown as disabled controls with a "Coming soon" tag (semantics: disabled, "..., coming soon"). They do nothing and send nothing. The Receipt screen route still exists but is no longer linked from here.
- A VIEWER sees "View only" with a way back to Activity instead of the form.
- Unsaved-changes confirmation and the Close (X) behaviour are unchanged.

## Error handling (`reportTransactionFailure`)

| Case | Behaviour |
|---|---|
| Load fails (network, 5xx) | Error state with Retry |
| 404 `Group not found` (load or write) | "That group is no longer available to you."; selection resets to the personal group; groups and lists reload |
| 404 `Transaction not found` on edit / delete | "That transaction no longer exists. The list was refreshed."; the sheet closes |
| 404 `Category not found` on save | The server message; categories reload; the chosen category is cleared |
| 403 | Dialog "Not allowed" with the server message and "Your role may have changed."; groups and lists reload; the sheet closes |
| 409 stale `version` | Dialog "Changed by someone else" with the server sentence and "The list was reloaded with the latest version."; lists reload; the sheet closes so the user reopens the fresh row |
| 409 archived / hidden category | Dialog "This cannot be done yet" with the server message verbatim; categories reload; the chosen category is cleared |
| 400 | Snack bar with the server message; the form stays |

## How Home and Reports should read transactions later

1. Take the group from `currentGroupProvider`.
2. Use `TransactionsRepository.summary(groupId, from, to)` for month totals and the per-category rows (`TransactionSummary`; rows are per stored category, not rolled up, group children under parents with `parentCategoryId`). Recent rows: `list(groupId, TransactionFilters.none, page: 0, size: 5)`.
3. Money is `int` paise; format with `formatPaise`. Draw categories with `CategoryGlyph(icon:, color:)`.
4. After a write call `refreshTransactions(ref)` so every consumer reloads.

## Tests (`frontend/test`)

`features/transactions/transactions_repository_test.dart` (every endpoint, query and body shape, decimal wire format, every status mapping, models and filters), `activity_test.dart` (list, day totals, paging incl. failed load-more, pull to refresh, every filter, loading / empty / error / group-gone states, VIEWER and EDITOR rules, detail, edit, nothing-changed, validation, 409 stale, 403, delete with confirm, 404 on delete, layout at 320x568 text 2.0), `add_expense_test.dart` (real categories, hidden / archived excluded, Coming soon controls, validation, save body, income, sub-category, plan summaries invalidated, 400 / 403 / 404 / 409 handling, VIEWER, date, unsaved-changes). `test/support/transactions_fakes.dart` gives `transactionsOverrides({repo, seeded})` (default: demo rows relative to the test clock) and `seedDemoTransactions`; `page_harness` and `ui_harness` include it. `/transactions` and `/add-expense` are in the a11y matrices (`a11y_baseline`, `overflow_matrix`, `r3_contrast`), the `test/ui` matrices and the goldens (`transactions_*`, `add_expense_*`, `dark_transactions`, `dark_add_expense`).

## Contract notes found while wiring (no backend code changed)

- The 404 kinds (`Group`, `Transaction`, `Category not found`) differ only by message text; the client reads the leading word. A stable error code would be safer.
- The 409 for a stale version and the 409 for an archived or hidden category differ only by message text (`isStale` looks for "changed by someone else").
- The list has dates only (`txnDate`), no time of day or created-at ordering within a day beyond `id desc`; the old mock rows showed a clock time, the real ones cannot.
- The amount cap in the form is 99,999,999.99 while the server accepts exactly 100,000,000.00; the form is one paisa stricter on purpose (unchanged validator).
- Transactions dated in a month before that month's plan exists are not linked to it (see "Known gap" in the API doc), so the Budget tab will not show them as spend; the client cannot influence this.
- Home still shows its own mock recent list and numbers (module 6).
