import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/db/seed_categories.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/categories/data/local_categories_repository.dart';
import 'package:spenticals/features/transactions/data/local_transactions_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late LocalCategoriesRepository repo;
  late String group;

  setUp(() async {
    // The default seed profile is what a real profile on the phone gets.
    db = AppDatabase(NativeDatabase.memory(), clock: () => DateTime(2026, 11, 15, 10));
    repo = LocalCategoriesRepository(db);
    group = await db.groupId();
  });
  tearDown(() => db.close());

  test('a new profile starts with exactly one example category and no sub-categories', () async {
    final all = await repo.list(group);
    expect(all.ofType(CategoryType.expense).map((c) => c.name), <String>['Groceries']);
    expect(all.ofType(CategoryType.income), isEmpty);
    expect(all.ofType(CategoryType.expense).single.children, isEmpty);
    expect(await db.select(db.categories).get(), hasLength(1));
  });

  test('the example keeps the shared id, so it matches the backend seed', () async {
    final row = (await db.select(db.categories).get()).single;
    expect(row.id, systemCategoryId('expense.groceries'));
    expect(row.isSystem, isTrue);
    expect(row.dirty, isFalse);
  });

  test('the user builds the rest: income category, sub-category, and a transaction in them', () async {
    final salary = await repo.create(group, name: 'Salary', type: CategoryType.income);
    final veg = await repo.create(group,
        name: 'Vegetables', type: CategoryType.expense, parentId: systemCategoryId('expense.groceries'));
    final txns = LocalTransactionsRepository(
        db, const LocalIdentity(userId: 'u', userName: 'Asha'));
    await txns.create(group,
        type: CategoryType.expense, amountPaise: 5000, categoryId: veg.id, date: DateTime(2026, 11, 10));
    await txns.create(group,
        type: CategoryType.income, amountPaise: 900000, categoryId: salary.id, date: DateTime(2026, 11, 1));

    final all = await repo.list(group);
    expect(all.ofType(CategoryType.expense).single.children.map((c) => c.name), <String>['Vegetables']);
    expect(all.ofType(CategoryType.income).map((c) => c.name), <String>['Salary']);
  });

  test('the example can be renamed and hidden like any default category', () async {
    final id = systemCategoryId('expense.groceries');
    await repo.update(group, id, displayName: 'Food');
    await repo.hide(group, id);
    final shown = (await repo.list(group, includeHidden: true)).ofType(CategoryType.expense).single;
    expect(shown.name, 'Food');
    expect(shown.hidden, isTrue);
  });

  test('the full profile still has the complete 72-row tree (tests, backend parity)', () async {
    final full = AppDatabase(NativeDatabase.memory(), seed: SeedProfile.full);
    expect(await full.select(full.categories).get(), hasLength(seedCategories.length));
    await full.close();
  });
}
