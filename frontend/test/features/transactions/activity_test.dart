import 'dart:async';

import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/categories/data/mock_categories_repository.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/transactions/data/mock_transactions_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:spenticals/features/transactions/presentation/widgets/transaction_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/categories_fakes.dart';
import '../../support/page_harness.dart';
import '../../support/plans_fakes.dart';
import '../../support/transactions_fakes.dart';

final _now = DateTime(2026, 3, 15, 9, 30);
const _big = Size(430, 1700);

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

class _Rig {
  _Rig(this.cats, this.txns);
  final MockCategoriesRepository cats;
  final MockTransactionsRepository txns;
}

_Rig _rig({bool seeded = true, bool slow = false}) {
  final cats = MockCategoriesRepository();
  final txns = slow
      ? _Slow(categories: cats)
      : MockTransactionsRepository(categories: cats);
  if (seeded) {
    seedDemoTransactions(txns, _now);
  } else {
    txns.today = DateTime(_now.year, _now.month, _now.day);
  }
  return _Rig(cats, txns);
}

List<Override> _overrides(_Rig r, {String? group}) => <Override>[
      clockProvider.overrideWithValue(() => _now),
      ...categoriesOverrides(r.cats),
      ...transactionsOverrides(repo: r.txns),
      if (group != null)
        selectedGroupIdProvider.overrideWith(() => PickedGroup(group)),
    ];

Future<void> _pump(WidgetTester tester, _Rig r,
    {String? group, Size size = _big, double textScale = 1.0}) async {
  await pumpAppPage(tester, '/transactions', const TransactionsPage(),
      size: size, textScale: textScale, overrides: _overrides(r, group: group));
  drainOverflow(tester);
}

Finder _sheetField(int i) => find
    .descendant(
        of: find.byType(TransactionSheet), matching: find.byType(TextField))
    .at(i);

Future<void> _openRow(WidgetTester tester, String title) async {
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadRoboto);

  group('list from the API', () {
    testWidgets('day headers use dayTotals net, rows and totals are exact',
        (tester) async {
      final r = _rig();
      await _pump(tester, r);
      expect(find.text('TODAY · −₹680'), findsOneWidget);
      expect(find.text('YESTERDAY · −₹4,140'), findsOneWidget);
      expect(find.text('3 MAR 2026 · +₹85,000'), findsOneWidget);
      expect(find.text('−₹680'), findsOneWidget);
      expect(find.text('−₹2,340'), findsOneWidget);
      expect(find.text('+₹85,000'), findsOneWidget);
      expect(find.text('₹4,820'), findsOneWidget); // spent: whole filtered set
      expect(find.text('₹85,000'), findsOneWidget); // received
      expect(find.text('Dining out'), findsOneWidget); // real category name
      expect(r.txns.calls.where((c) => c.startsWith('list:g-personal:0')),
          isNotEmpty);
      // no invented tags
      expect(find.text('Verified'), findsNothing);
      expect(find.text('Receipt'), findsNothing);
      expect(find.text('Recurring'), findsOneWidget); // the bottom tab only
    });

    testWidgets('only the current group is shown', (tester) async {
      final r = _rig();
      await _pump(tester, r);
      expect(find.text('My taxi'), findsNothing);
      expect(find.text('Flat rent share'), findsNothing);
    });

    testWidgets('paged loading appends pages and finishes', (tester) async {
      final r = _rig(seeded: false);
      for (var i = 1; i <= 45; i++) {
        r.txns.seed('g-personal',
            type: CategoryType.expense,
            amountPaise: 1000 * i,
            categoryId: 'sys-dining',
            date: DateTime(2026, 3, 10),
            description: 'Item ${i.toString().padLeft(2, '0')}');
      }
      await _pump(tester, r, size: const Size(430, 6000));
      expect(find.textContaining('Item '), findsNWidgets(20));
      expect(find.text('Load more (25 left)'), findsOneWidget);
      // the day header already carries the FULL day total (45 rows), not the page sum
      expect(find.textContaining('10 MAR 2026 · −₹'), findsOneWidget);
      expect(find.text('10 MAR 2026 · −₹10,350'), findsOneWidget);
      await tester.tap(find.text('Load more (25 left)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Item '), findsNWidgets(40));
      expect(r.txns.calls, contains('list:g-personal:1'));
      await tester.tap(find.text('Load more (5 left)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Item '), findsNWidgets(45));
      expect(find.textContaining('Load more'), findsNothing);
      expect(find.text('45 transactions'), findsOneWidget);
    });

    testWidgets('a failed "load more" keeps the rows and can be retried',
        (tester) async {
      final r = _rig(seeded: false);
      for (var i = 1; i <= 25; i++) {
        r.txns.seed('g-personal',
            type: CategoryType.expense,
            amountPaise: 100,
            categoryId: 'sys-dining',
            date: DateTime(2026, 3, 10),
            description: 'Row $i');
      }
      await _pump(tester, r, size: const Size(430, 6000));
      r.txns.failNext =
          const TransactionUnavailableFailure('Could not connect.');
      await tester.tap(find.textContaining('Load more'));
      await tester.pumpAndSettle();
      expect(find.textContaining("Couldn't load more. Could not connect."),
          findsOneWidget);
      expect(find.textContaining('Row '), findsNWidgets(20));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Row '), findsNWidgets(25));
    });

    testWidgets('pull to refresh reloads from page 0', (tester) async {
      final r = _rig();
      await _pump(tester, r);
      final before =
          r.txns.calls.where((c) => c == 'list:g-personal:0').length;
      r.txns.seed('g-personal',
          type: CategoryType.expense,
          amountPaise: 5000,
          categoryId: 'sys-dining',
          date: DateTime(2026, 3, 15),
          description: 'Added elsewhere');
      await tester.fling(find.byType(ListView).first, const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(r.txns.calls.where((c) => c == 'list:g-personal:0').length,
          greaterThan(before));
      expect(find.text('Added elsewhere'), findsOneWidget);
    });
  });

  group('filters', () {
    testWidgets('type chips send type and filter the list', (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await tester.tap(find.bySemanticsLabel('Income filter'));
      await tester.pumpAndSettle();
      expect(r.txns.lastFilters!.type, CategoryType.income);
      expect(find.text('Salary credit'), findsOneWidget);
      expect(find.text('Pizza Palace'), findsNothing);
      expect(find.text('₹0'), findsOneWidget); // spent is 0 inside the filter

      await tester.tap(find.bySemanticsLabel('Expense filter'));
      await tester.pumpAndSettle();
      expect(r.txns.lastFilters!.type, CategoryType.expense);
      expect(find.text('Salary credit'), findsNothing);
      expect(find.text('Pizza Palace'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('All filter'));
      await tester.pumpAndSettle();
      expect(r.txns.lastFilters!.type, isNull);
      expect(find.text('Salary credit'), findsOneWidget);
    });

    testWidgets('search is debounced, trimmed and sent as q', (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await tester.enterText(find.byType(TextField), '  basket ');
      await tester.pump(const Duration(milliseconds: 100));
      expect(r.txns.lastFilters!.query, ''); // not yet
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(r.txns.lastFilters!.query, 'basket');
      expect(find.text('Big Basket'), findsOneWidget);
      expect(find.text('Pizza Palace'), findsNothing);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('No matches for “zzz”'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('No matches for “zzz”'), findsNothing);
      expect(r.txns.lastFilters!.isActive, isFalse);
      expect(find.text('Pizza Palace'), findsOneWidget);
    });

    testWidgets('category filter picks from the real categories',
        (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await tester.tap(find.bySemanticsLabel('Filters filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Category: All categories'));
      await tester.pumpAndSettle();
      expect(find.text('Groceries'), findsWidgets);
      await tester.tap(find.text('Groceries').last);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Category: Groceries'), findsOneWidget);
      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();
      expect(r.txns.lastFilters!.categoryId, 'sys-groceries');
      expect(find.text('Big Basket'), findsOneWidget);
      expect(find.text('Pizza Palace'), findsNothing);
      expect(find.text('Filters · 1'), findsOneWidget);
    });

    testWidgets('date range: from sends from, an inverted range is blocked',
        (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await tester.tap(find.bySemanticsLabel('Filters filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('From: Any'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('14'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('From: 14 Mar 2026'), findsOneWidget);
      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();
      expect(r.txns.lastFilters!.from, DateTime(2026, 3, 14));
      expect(find.text('Salary credit'), findsNothing); // 3 Mar is before
      expect(find.text('Big Basket'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Filters · 1 filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('To: Any'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('The start date must be on or before the end date.'),
          findsOneWidget);
      final apply = tester.widget<TextButton>(find.ancestor(
          of: find.text('Apply filters'), matching: find.byType(TextButton)));
      expect(apply.onPressed, isNull);
    });

    testWidgets('Clear category and dates resets only those', (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await tester.tap(find.bySemanticsLabel('Filters filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('From: Any'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('14'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Filters · 1 filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear category and dates'));
      await tester.pumpAndSettle();
      expect(r.txns.lastFilters!.from, isNull);
      expect(find.text('Salary credit'), findsOneWidget);
    });
  });

  group('states', () {
    testWidgets('loading shows skeletons', (tester) async {
      final r = _rig(slow: true);
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: _big, settle: false, overrides: _overrides(r));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(BmSkeleton), findsWidgets);
      (r.txns as _Slow).gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Pizza Palace'), findsOneWidget);
    });

    testWidgets('empty: Add expense action opens the form', (tester) async {
      final r = _rig(seeded: false);
      final router = await pumpAppPage(
          tester, '/transactions', const TransactionsPage(),
          overrides: _overrides(r));
      drainOverflow(tester);
      expect(find.text('No transactions yet'), findsOneWidget);
      await tester.tap(find.text('Add expense'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/add-expense');
    });

    testWidgets('error shows the message and Retry recovers', (tester) async {
      final r = _rig();
      r.txns.failure =
          const TransactionUnavailableFailure('Could not connect to the server.');
      await _pump(tester, r);
      expect(find.byType(BmErrorState), findsOneWidget);
      expect(find.text('Could not connect to the server.'), findsOneWidget);
      r.txns.failure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Pizza Palace'), findsOneWidget);
    });

    testWidgets('404 Group not found resets to the personal group',
        (tester) async {
      final r = _rig();
      r.txns.failure = const TransactionNotFoundFailure('Group not found');
      await _pump(tester, r, group: 'g-family');
      expect(find.text('That group is no longer available to you.'),
          findsOneWidget);
    });

    testWidgets('VIEWER: sees the rows, no edit controls, no Add action',
        (tester) async {
      final r = _rig();
      await _pump(tester, r, group: 'g-flat');
      expect(find.text('Flat rent share'), findsOneWidget);
      await _openRow(tester, 'Flat rent share');
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      expect(find.text('Close'), findsOneWidget);
      expect(find.text('Housing & rent'), findsWidgets);
    });

    testWidgets('VIEWER empty state offers no Add expense', (tester) async {
      final r = _rig(seeded: false);
      await _pump(tester, r, group: 'g-flat');
      expect(find.text('No transactions yet'), findsOneWidget);
      expect(find.text('Add expense'), findsNothing);
      expect(find.textContaining('Nothing has been added to Flat 302'),
          findsOneWidget);
    });

    testWidgets('EDITOR can change own rows only; creators are shown',
        (tester) async {
      final r = _rig();
      await _pump(tester, r, group: 'g-business');
      expect(find.text('by Ada'), findsOneWidget);
      expect(find.text('by Ben'), findsOneWidget);
      await _openRow(tester, 'My taxi');
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      await tester.tap(find.text('Delete').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Edit'))).pop();
      await tester.pumpAndSettle();
      await _openRow(tester, 'Ben taxi');
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
    });
  });

  group('detail, edit and delete', () {
    testWidgets('detail sheet shows the facts', (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await _openRow(tester, 'Big Basket');
      expect(find.text('Type'), findsOneWidget);
      expect(find.text('Expense'), findsWidgets);
      expect(find.text('Groceries'), findsWidgets);
      expect(find.text('15 Mar 2026'), findsNothing);
      expect(find.text('14 Mar 2026'), findsOneWidget);
      expect(find.text('Added by'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
    });

    testWidgets('edit: only changed fields are sent with the version',
        (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await _openRow(tester, 'Pizza Palace');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(_sheetField(0), '720.50');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(r.txns.calls, contains('update:g-personal:txn-0001:0'));
      expect(find.text('Transaction updated'), findsOneWidget);
      expect(find.text('−₹720.50'), findsOneWidget);
      expect(find.text('Save changes'), findsNothing); // sheet closed
    });

    testWidgets('edit: nothing changed does not call the API', (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await _openRow(tester, 'Pizza Palace');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('No changes to save.'), findsOneWidget);
      expect(r.txns.calls.where((c) => c.startsWith('update')), isEmpty);
    });

    testWidgets('edit: invalid amount is shown and not sent', (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await _openRow(tester, 'Pizza Palace');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(_sheetField(0), '0');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Enter an amount greater than ₹0.'), findsOneWidget);
      expect(r.txns.calls.where((c) => c.startsWith('update')), isEmpty);
    });

    testWidgets('edit: category from the picker and cleared description',
        (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await _openRow(tester, 'Pizza Palace');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Category: Dining out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Transport').last);
      await tester.pumpAndSettle();
      await tester.enterText(_sheetField(1), '');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      final row = (await r.txns.get('g-personal', 'txn-0001'));
      expect(row.categoryId, 'sys-transport');
      expect(row.description, isNull);
      expect(find.text('Transport'), findsWidgets); // the title falls back to it
    });

    testWidgets('409 stale version: reloads, tells the user, can retry',
        (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await _openRow(tester, 'Pizza Palace');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      r.txns.touch('txn-0001'); // somebody else changed it: version is now 1
      await tester.enterText(_sheetField(0), '999');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Changed by someone else'), findsOneWidget);
      expect(find.textContaining('The list was reloaded'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Save changes'), findsNothing); // sheet closed
      // the reloaded row carries version 1 and the retry succeeds
      await _openRow(tester, 'Pizza Palace');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(_sheetField(0), '999');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(r.txns.calls, contains('update:g-personal:txn-0001:1'));
      expect(find.text('−₹999'), findsOneWidget);
    });

    testWidgets('403 on save: Not allowed dialog, lists reload', (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await _openRow(tester, 'Pizza Palace');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(_sheetField(0), '5');
      r.txns.failNext = const TransactionForbiddenFailure(
          'You can only change your own transactions');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Not allowed'), findsOneWidget);
      expect(find.textContaining('Your role may have changed.'),
          findsOneWidget);
    });

    testWidgets('delete asks first, then removes the row and refreshes totals',
        (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await _openRow(tester, 'Big Basket');
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this transaction?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(r.txns.calls.where((c) => c.startsWith('delete')), isEmpty);

      await tester.tap(find.text('Delete').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete').last);
      await tester.pumpAndSettle();
      expect(r.txns.calls, contains('delete:g-personal:txn-0002'));
      expect(find.text('Transaction deleted'), findsOneWidget);
      expect(find.text('Big Basket'), findsNothing);
      expect(find.text('₹2,480'), findsOneWidget); // spent 4,820 - 2,340
    });

    testWidgets('delete of a row someone else removed: 404 message, list refreshed',
        (tester) async {
      final r = _rig();
      await _pump(tester, r);
      await _openRow(tester, 'Big Basket');
      r.txns.removeSilently('txn-0002');
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete').last);
      await tester.pumpAndSettle();
      expect(find.text('That transaction no longer exists. The list was refreshed.'),
          findsOneWidget);
      expect(find.text('Big Basket'), findsNothing);
    });
  });

  group('layout at 320x568, text 2.0', () {
    Future<void> clean(WidgetTester tester) async {
      final e = tester.takeException();
      expect(e, isNull, reason: e is FlutterError ? e.toStringDeep() : '$e');
    }

    testWidgets('data, empty, error', (tester) async {
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: const Size(320, 568),
          textScale: 2.0,
          overrides: _overrides(_rig()));
      await clean(tester);
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: const Size(320, 568),
          textScale: 2.0,
          overrides: _overrides(_rig(seeded: false)));
      await clean(tester);
      final bad = _rig()
        ..txns.failure = const TransactionUnavailableFailure('Offline.');
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: const Size(320, 568),
          textScale: 2.0,
          overrides: _overrides(bad));
      await clean(tester);
    });

    testWidgets('loading, detail, edit and filter sheets', (tester) async {
      final slow = _rig(slow: true);
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: const Size(320, 568),
          textScale: 2.0,
          settle: false,
          overrides: _overrides(slow));
      await tester.pump(const Duration(milliseconds: 100));
      await clean(tester);
      (slow.txns as _Slow).gate.complete();
      await tester.pumpAndSettle();
      await clean(tester);

      await Scrollable.ensureVisible(
          tester.element(find.text('Pizza Palace')),
          alignment: 0.3);
      await tester.pump();
      await tester.tap(find.text('Pizza Palace'));
      await tester.pumpAndSettle();
      await clean(tester);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await clean(tester);
    });

    testWidgets('filter sheet', (tester) async {
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: const Size(320, 568),
          textScale: 2.0,
          overrides: _overrides(_rig()));
      await tester.scrollUntilVisible(find.bySemanticsLabel('Filters filter'), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.bySemanticsLabel('Filters filter'));
      await tester.pumpAndSettle();
      await clean(tester);
    });
  });
}
