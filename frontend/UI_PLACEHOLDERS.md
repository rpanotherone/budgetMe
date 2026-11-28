# UI placeholders (controls that show "<feature> is coming soon")

Rule: no tappable is a silent no-op. A control whose backend module is not built yet calls `showComingSoon` /
`comingSoon(context, 'X')` (or the wrappers `ComingSoonTap`, `BmComingSoonButton`, `MasterIconRow(comingSoon: ...)`),
which shows the snack bar "X is coming soon". A source guard test (`test/guards/source_guards_test.dart`) fails the
build on `onPressed: () {}`-style no-ops. Line numbers are approximate; search for the label.

Real local controls (not placeholders): Add Expense form (validation, pickers, recurring, discard confirm; saves to an
in-memory `ExpenseDraftSink`), Transactions filters and search, Export "include" switches, Icon manager icon/colour
selection, Sync status banner dismiss, Profile biometric preference (stored on the device; the OS biometric prompt is
not wired), Appearance (theme mode, persisted with shared_preferences).

Groups is wired to the real API (module 1; split screen stays mock-backed). Deferred-module pages (Categories, Loans, Investments, Reports, Export, Icon manager) have NO entry points in
the app (FE-042); they are reachable only by deep link until their module ships. Their controls below are placeholders.

| Page (file) | Control / label | What it does when wired | Depends on |
|---|---|---|---|
| budgets/budget_plan_page.dart | Continue to Review | go to the Review step with real totals | Module 4 budgets |
| budgets/budget_plan_page.dart | Edit plan, Add category, Edit <name> allocation | edit the plan envelope, add a category row, edit an allocation (alert thresholds 75/80/90, default 80) | Modules 3-4 plans/budgets |
| categories/categories_page.dart | Add category, Save Category, Category details, name/colour/icon/parent inputs | create/edit categories (colour stored as a palette key) | Module 2 categories |
| exports/export_page.dart | Generate Export, format cards, date boxes, Share via ... | generate CSV/PDF, pick a range, share | Module 9 reports/export |
| groups/groups_page.dart | Create group, Open <group>, Invite member, Send reminders | group CRUD, invites, split reminders | Modules 1 and 8 groups/splits |
| icons/icon_manager_page.dart | Search icons, category filters, Custom colour, Apply to Category | filter icons, custom colour, save to a category | Modules 2 and 16 |
| investments/investments_page.dart | Add investment, Holding details | add/open holdings | Module 12 investments |
| loans/loans_page.dart | Add loan, Loan details, Record Repayment | add/open loans, record repayment | Module 11 loans |
| notifications/notifications_page.dart | Notification settings, Mark all read, Alerts/Insights/System filters, View budget, Dismiss | channel prefs, read state, filters, actions | Module 7 notifications |
| reports/reports_page.dart | Previous month, quarter, Custom range | switch the report period | Module 9 reports |
| sync/sync_status_page.dart | Sync when online, Keep mine, Use server | manual sync, conflict resolution | Module 13 offline sync |
| transactions/add_expense_page.dart | Attach receipt | capture/upload a receipt (max 10 MB) | Module 10 receipts |
| transactions/transactions_page.dart | More filters | category/date/amount filters | Module 5 transactions |
| users/profile_page.dart | Currency, Notification preferences, Language, Change Password | edit those settings | Module 16 extras / auth change-password endpoint |

Mock-backed data (replace with repositories when the module ships): Home dashboard and Transactions list
(`features/home/data/dashboard_repository.dart`, `features/transactions/data/transactions_repository.dart`, previewable
with `?mock=loading|empty|error|overBudget|data` in non-release builds), mock categories/plans
(`features/categories/data/mock_categories.dart`), Budget plan numbers, Group split, Loans, Investments, Reports, Sync,
Notifications pages (static sample data, amounts shown with the shared INR formatter or `₹` literals).
