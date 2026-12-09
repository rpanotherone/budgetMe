import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/db/seed_categories.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/features/budgets/data/local_plans_repository.dart';
import 'package:spenticals/features/categories/data/local_categories_repository.dart';
import 'package:spenticals/features/home/data/local_dashboard_repository.dart';
import 'package:spenticals/features/transactions/data/local_transactions_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';

/// Fixed "now" of the local tests: 15 Nov 2026.
DateTime fixedNow() => DateTime(2026, 11, 15, 10);

/// A fresh in-memory profile database (the DATA_SOURCE=local test mode).
AppDatabase memoryDb({DateTime Function()? clock}) {
  // Several independent in-memory databases per test file is the point of the isolation tests.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(NativeDatabase.memory(),
      clock: clock ?? fixedNow, seed: SeedProfile.full);
}

/// Everything a repository test needs.
class LocalHarness {
  LocalHarness._(this.db, this.group, this.me)
      : categories = LocalCategoriesRepository(db),
        plans = LocalPlansRepository(db),
        transactions = LocalTransactionsRepository(db, me) {
    dashboard = LocalDashboardRepository(db, plans, transactions);
  }

  static Future<LocalHarness> create({
    DateTime Function()? clock,
    LocalIdentity me = const LocalIdentity(userId: 'u-asha', userName: 'Asha'),
  }) async {
    final db = memoryDb(clock: clock);
    return LocalHarness._(db, await db.groupId(), me);
  }

  /// A harness over a database someone else opened (for example by unlocking a profile).
  static Future<LocalHarness> createOn(AppDatabase db, String group,
          {LocalIdentity me = const LocalIdentity(userId: 'u-asha', userName: 'Asha')}) async =>
      LocalHarness._(db, group, me);

  final AppDatabase db;
  final String group;
  final LocalIdentity me;
  final LocalCategoriesRepository categories;
  final LocalPlansRepository plans;
  final LocalTransactionsRepository transactions;
  late final LocalDashboardRepository dashboard;

  LocalSession get session => LocalSession(identity: me, database: db);

  /// Seeded system category id by key, e.g. `expense.groceries.milk_dairy`.
  String sys(String key) => systemCategoryId(key);

  Future<void> close() => db.close();
}
