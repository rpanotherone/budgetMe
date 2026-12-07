import 'dart:async';

import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/categories/data/mock_categories_repository.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/transactions/data/mock_transactions_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/categories_fakes.dart';
import '../support/page_harness.dart';
import '../support/plans_fakes.dart';
import '../support/transactions_fakes.dart';

/// The Activity and Add expense STATES (not only the default one the page matrices pump): overflow at 320x568 with
/// text scale 2.0 and at 360 wide for 1.0 / 1.3 / 2.0, plus tap target size and labels (same guidelines as
/// `a11y_baseline_test.dart`).
final _now = DateTime(2026, 3, 15, 9, 30);

class _Slow extends MockTransactionsRepository {
  _Slow({required super.categories});
  final Completer<void> gate = Completer<void>();

  @override
  Future<TransactionPage> list(String groupId, TransactionFilters filters,
      {int page = 0, int size = 20}) async {
    await gate.future;
    return super.list(groupId, filters, page: page, size: size);
  }
}

typedef _Setup = Future<void> Function(WidgetTester tester);

class _Case {
  const _Case(this.page, this.repo, {this.group, this.after});
  final Widget page;
  final MockTransactionsRepository Function(MockCategoriesRepository) repo;
  final String? group;
  final _Setup? after;
}

MockTransactionsRepository _seeded(MockCategoriesRepository c) {
  final r = MockTransactionsRepository(categories: c);
  seedDemoTransactions(r, _now);
  return r;
}

MockTransactionsRepository _empty(MockCategoriesRepository c) =>
    MockTransactionsRepository(categories: c)..today = DateTime(2026, 3, 15);

/// Opens a row even on a short screen, where the bottom nav covers the last rows.
Future<void> _row(WidgetTester tester, String title) async {
  final f = find.text(title);
  await Scrollable.ensureVisible(f.evaluate().first, alignment: 0.3);
  await tester.pump();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    expect(await loadRoboto(), isTrue,
        reason: 'Roboto not found under FLUTTER_ROOT; run via `flutter test`');
  });

  final cases = <String, _Case>{
    'activity data': _Case(const TransactionsPage(), _seeded),
    'activity empty': _Case(const TransactionsPage(), _empty),
    'activity error': _Case(
        const TransactionsPage(),
        (c) => _seeded(c)
          ..failure = const TransactionUnavailableFailure(
              'Could not connect to the server.')),
    'activity viewer': _Case(const TransactionsPage(), _seeded, group: 'g-flat'),
    'activity viewer empty':
        _Case(const TransactionsPage(), _empty, group: 'g-flat'),
    'activity editor': _Case(const TransactionsPage(), _seeded,
        group: 'g-business'),
    'activity detail sheet': _Case(const TransactionsPage(), _seeded,
        after: (t) => _row(t, 'Pizza Palace')),
    'activity detail sheet (viewer)': _Case(const TransactionsPage(), _seeded,
        group: 'g-flat', after: (t) => _row(t, 'Flat rent share')),
    'activity edit sheet': _Case(const TransactionsPage(), _seeded,
        after: (t) async {
      await _row(t, 'Pizza Palace');
      await _tap(t, find.text('Edit'));
    }),
    'activity delete confirm': _Case(const TransactionsPage(), _seeded,
        after: (t) async {
      await _row(t, 'Pizza Palace');
      await _tap(t, find.text('Delete'));
    }),
    'activity filters sheet': _Case(const TransactionsPage(), _seeded,
        after: (t) async {
      await t.scrollUntilVisible(find.bySemanticsLabel('Filters filter'), 100,
          scrollable: find.byType(Scrollable).first);
      await _tap(t, find.bySemanticsLabel('Filters filter'));
    }),
    'activity no results': _Case(const TransactionsPage(), _seeded,
        after: (t) async {
      await t.enterText(find.byType(TextField).first, 'zzz');
      await t.pump(const Duration(milliseconds: 500));
      await t.pumpAndSettle();
    }),
    'add expense': _Case(const AddExpensePage(), _seeded),
    'add expense income': _Case(const AddExpensePage(), _seeded,
        after: (t) => _tap(t, find.bySemanticsLabel('Income'))),
    'add expense viewer':
        _Case(const AddExpensePage(), _seeded, group: 'g-flat'),
    'add expense category picker': _Case(const AddExpensePage(), _seeded,
        after: (t) => _tap(t, find.text('More'))),
    'add expense validation': _Case(const AddExpensePage(), _seeded,
        after: (t) => _tap(t, find.text('Save Expense'))),
  };

  Future<void> pumpCase(
      WidgetTester tester, _Case c, Size size, double scale) async {
    final cats = MockCategoriesRepository();
    final txns = c.repo(cats);
    await pumpAppPage(
      tester,
      c.page is AddExpensePage ? '/add-expense' : '/transactions',
      c.page,
      size: size,
      textScale: scale,
      overrides: <Override>[
        clockProvider.overrideWithValue(() => _now),
        ...categoriesOverrides(cats),
        ...transactionsOverrides(repo: txns),
        if (c.group != null)
          selectedGroupIdProvider.overrideWith(() => PickedGroup(c.group!)),
      ],
    );
    if (c.after != null) await c.after!(tester);
  }

  for (final e in cases.entries) {
    for (final s in <(String, Size, double)>[
      ('320x568 @2.0', const Size(320, 568), 2.0),
      ('360x740 @1.0', const Size(360, 740), 1.0),
      ('360x740 @1.3', const Size(360, 740), 1.3),
      ('360x740 @2.0', const Size(360, 740), 2.0),
    ]) {
      testWidgets('${e.key} ${s.$1}: no overflow', (tester) async {
        await pumpCase(tester, e.value, s.$2, s.$3);
        final err = tester.takeException();
        expect(err, isNull,
            reason: err is FlutterError ? err.toStringDeep() : '$err');
      });
    }

    testWidgets('${e.key} @360px: tap targets >= 48dp and labelled',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpCase(tester, e.value, const Size(360, 740), 1.0);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }

  testWidgets('activity loading state: no overflow at 320x568 @2.0',
      (tester) async {
    final cats = MockCategoriesRepository();
    final slow = _Slow(categories: cats)..today = DateTime(2026, 3, 15);
    await pumpAppPage(tester, '/transactions', const TransactionsPage(),
        size: const Size(320, 568),
        textScale: 2.0,
        settle: false,
        overrides: <Override>[
          clockProvider.overrideWithValue(() => _now),
          ...categoriesOverrides(cats),
          ...transactionsOverrides(repo: slow),
        ]);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    slow.gate.complete();
    await tester.pumpAndSettle();
  });
}
