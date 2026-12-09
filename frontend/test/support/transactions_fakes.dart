import 'receipts_fakes.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/transactions/data/mock_transactions_repository.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Rows every harness shows by default (relative to [today], so day headers never depend on the real date):
/// g-personal has two today/yesterday expenses and an older salary; g-business has one row of mine (EDITOR) and
/// one of Ben; g-flat (VIEWER) has one row.
void seedDemoTransactions(MockTransactionsRepository repo, DateTime today) {
  final t = DateTime(today.year, today.month, today.day);
  repo.today = t;
  repo.seed('g-personal',
      type: CategoryType.expense,
      amountPaise: 68000,
      categoryId: 'sys-dining',
      date: t,
      description: 'Pizza Palace');
  repo.seed('g-personal',
      type: CategoryType.expense,
      amountPaise: 234000,
      categoryId: 'sys-groceries',
      date: t.subtract(const Duration(days: 1)),
      description: 'Big Basket');
  repo.seed('g-personal',
      type: CategoryType.expense,
      amountPaise: 180000,
      categoryId: 'sys-housing',
      date: t.subtract(const Duration(days: 1)),
      description: 'Electricity bill');
  repo.seed('g-personal',
      type: CategoryType.income,
      amountPaise: 8500000,
      categoryId: 'sys-salary',
      date: t.subtract(const Duration(days: 12)),
      description: 'Salary credit');
  repo.seed('g-business',
      type: CategoryType.expense,
      amountPaise: 50000,
      categoryId: 'sys-transport',
      date: t,
      description: 'My taxi');
  repo.seed('g-business',
      type: CategoryType.expense,
      amountPaise: 75000,
      categoryId: 'sys-transport',
      date: t,
      description: 'Ben taxi',
      createdById: '2');
  repo.seed('g-flat',
      type: CategoryType.expense,
      amountPaise: 120000,
      categoryId: 'sys-housing',
      date: t,
      description: 'Flat rent share');
}

/// Overrides that serve Activity and Add expense from the in-memory test double. Without [repo] the demo rows above
/// are seeded relative to the app clock of the test; pass `seeded: false` for an empty list or your own [repo].
/// The double shares the categories repository of the harness, so category names and visibility match.
List<Override> transactionsOverrides(
        {MockTransactionsRepository? repo, bool seeded = true}) =>
    <Override>[
      transactionsRepositoryProvider.overrideWith((ref) {
        final r = repo ??
            MockTransactionsRepository(
                categories: ref.watch(categoriesRepositoryProvider));
        if (repo == null) {
          final now = ref.watch(clockProvider)();
          if (seeded) {
            seedDemoTransactions(r, now);
          } else {
            r.today = DateTime(now.year, now.month, now.day);
          }
        }
        return r;
      }),
      ...receiptsOverrides(),
    ];
