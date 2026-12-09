import 'package:drift/drift.dart';

/// Sync metadata every synced table carries (docs/local/LOCAL_FIRST_DESIGN.md, "Sync metadata"):
///  * `id`         client-generated UUID (system categories use the backend's stable md5 ids),
///  * `created_at`, `updated_at`  epoch milliseconds (UTC),
///  * `deleted_at` tombstone (epoch ms). Rows are never physically removed, so a future sync can send deletions,
///  * `version`    starts at 0 and goes up by 1 on every real change (same contract as `transactions.version`),
///  * `dirty`      true until the sync module has pushed the row.
mixin SyncColumns on Table {
  TextColumn get id => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();
  IntColumn get version => integer().withDefault(const Constant(0))();
  BoolColumn get dirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => <Column>{id};
}

/// Small key/value table of the profile database (local group id). Not synced.
@DataClassName('MetaRow')
class LocalMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => <Column>{key};
}

/// Categories: the shared default tree (`is_system`, `group_id` null) plus this group's custom ones.
@DataClassName('CategoryRow')
class Categories extends Table with SyncColumns {
  TextColumn get groupId => text().nullable()();
  TextColumn get parentId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get icon => text().nullable()();
  TextColumn get color => text().nullable()();
  BoolColumn get isSystem => boolean().withDefault(const Constant(false))();

  /// `EXPENSE` or `INCOME`.
  TextColumn get type => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get archivedAt => integer().nullable()();
}

/// The group's view of a category: hidden flag and, for system categories, name/icon/colour overrides.
@DataClassName('CategorySettingRow')
class CategorySettings extends Table with SyncColumns {
  TextColumn get groupId => text()();
  TextColumn get categoryId => text()();
  TextColumn get displayName => text().nullable()();
  TextColumn get icon => text().nullable()();
  TextColumn get color => text().nullable()();
  BoolColumn get hidden => boolean().withDefault(const Constant(false))();
}

/// Monthly plans (money in integer paise, dates as `YYYY-MM-DD` text).
@DataClassName('PlanRow')
class Plans extends Table with SyncColumns {
  TextColumn get groupId => text()();
  TextColumn get name => text()();
  TextColumn get currency => text().withDefault(const Constant('INR'))();
  TextColumn get periodType => text().withDefault(const Constant('MONTHLY'))();
  TextColumn get startDate => text()();
  TextColumn get endDate => text()();
  IntColumn get totalPaise => integer().withDefault(const Constant(0))();
  IntColumn get archivedAt => integer().nullable()();
}

/// One allocation per (plan, category).
@DataClassName('AllocationRow')
class BudgetAllocations extends Table with SyncColumns {
  TextColumn get planId => text()();
  TextColumn get categoryId => text()();
  IntColumn get amountPaise => integer()();

  /// 75, 80, 90 or null (= default 80).
  IntColumn get alertThresholdPct => integer().nullable()();
  TextColumn get periodStart => text()();
  TextColumn get periodEnd => text()();
}

/// Income and expense entries.
@DataClassName('TransactionRow')
class Transactions extends Table with SyncColumns {
  TextColumn get groupId => text()();

  /// The profile that created it (the owner, ADMIN, locally).
  TextColumn get userId => text()();
  TextColumn get planId => text().nullable()();
  TextColumn get categoryId => text().nullable()();

  /// `EXPENSE` or `INCOME`.
  TextColumn get type => text()();
  IntColumn get amountPaise => integer()();
  TextColumn get txnDate => text()();
  TextColumn get description => text().nullable()();

  /// The recurring rule that created it, if any.
  TextColumn get recurringRuleId => text().nullable()();
}

/// Append-only log of every local write, for the future sync module (module 13). `op` is insert, update or delete.
@DataClassName('ChangeLogRow')
class ChangeLog extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get entity => text()();
  TextColumn get entityId => text()();
  TextColumn get op => text()();
  IntColumn get at => integer()();

  /// Set by the sync module once the change was pushed.
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

/// Repeating income or expense: the app adds the entries that came due (feature 0.4.0, recurring).
@DataClassName('RecurringRuleRow')
class RecurringRules extends Table with SyncColumns {
  TextColumn get groupId => text()();

  /// `EXPENSE` or `INCOME`.
  TextColumn get type => text()();
  IntColumn get amountPaise => integer()();
  TextColumn get categoryId => text()();
  TextColumn get description => text().nullable()();

  /// `DAILY`, `WEEKLY`, `MONTHLY` or `YEARLY`.
  TextColumn get frequency => text()();
  TextColumn get startDate => text()();
  TextColumn get endDate => text().nullable()();

  /// Day of the newest entry created for this rule (`YYYY-MM-DD`); null before the first one.
  TextColumn get lastCreated => text().nullable()();
}

/// Money borrowed or lent. The balance is the amount minus the repayments (nothing is accrued).
@DataClassName('LoanRow')
class Loans extends Table with SyncColumns {
  TextColumn get groupId => text()();

  /// `BORROWED` or `LENT`.
  TextColumn get direction => text()();
  TextColumn get name => text()();
  IntColumn get principalPaise => integer()();
  RealColumn get interestRate => real().nullable()();
  IntColumn get emiPaise => integer().nullable()();
  TextColumn get startDate => text()();
  TextColumn get dueDate => text().nullable()();
  TextColumn get note => text().nullable()();
}

@DataClassName('LoanPaymentRow')
class LoanPayments extends Table with SyncColumns {
  TextColumn get loanId => text()();
  IntColumn get amountPaise => integer()();
  TextColumn get paidOn => text()();
  TextColumn get note => text().nullable()();
}

/// A holding: what was put in and the value the person last typed in (no price feed).
/// The photo attached to a transaction (at most one).
@DataClassName('ReceiptRow')
class Receipts extends Table with SyncColumns {
  TextColumn get transactionId => text()();
  TextColumn get contentType => text()();
  BlobColumn get bytes => blob()();
}

@DataClassName('SpendingRuleRow')
class SpendingRules extends Table with SyncColumns {
  TextColumn get groupId => text()();

  /// `KEYWORD` (keyword and category) or `LARGE` (amount).
  TextColumn get kind => text()();
  TextColumn get keyword => text().nullable()();
  TextColumn get categoryId => text().nullable()();
  IntColumn get amountPaise => integer().nullable()();
}

@DataClassName('InvestmentRow')
class Investments extends Table with SyncColumns {
  TextColumn get groupId => text()();
  TextColumn get name => text()();

  /// `STOCK`, `MF`, `FD`, `REAL_ESTATE`, `GOLD` or `OTHER`.
  TextColumn get type => text()();
  IntColumn get investedPaise => integer()();
  IntColumn get currentPaise => integer()();
  TextColumn get startDate => text()();
  TextColumn get note => text().nullable()();
}
