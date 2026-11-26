import 'package:budgetme/core/mock/mock_scenario.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/widgets/states/bm_states.dart';
import 'package:budgetme/features/home/presentation/pages/home_page.dart';
import 'package:budgetme/features/transactions/data/expense_draft_sink.dart';
import 'package:budgetme/features/transactions/data/money_entry.dart';
import 'package:budgetme/features/transactions/presentation/pages/transactions_page.dart';
import 'package:budgetme/features/categories/data/mock_categories.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

final _now = DateTime(2026, 3, 15, 9, 30); // a Sunday morning

Override _clock([DateTime? t]) =>
    clockProvider.overrideWithValue(() => t ?? _now);

void main() {
  setUpAll(loadRoboto);

  group('Home', () {
    testWidgets('data: dashboard from the mock repository, formatted in INR',
        (tester) async {
      await pumpAppPage(tester, '/home', const HomePage(),
          size: const Size(430, 1600), overrides: [_clock()]);
      drainOverflow(tester);
      expect(find.text('March 2026 Budget'), findsOneWidget);
      expect(find.text('Good morning,'), findsOneWidget);
      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(find.text('₹85,000'), findsWidgets); // income
      expect(find.text('₹17,200'), findsOneWidget); // v2 hero: amount left
      expect(find.textContaining('left of ₹60,000'), findsOneWidget);
      expect(find.text('71% used'), findsOneWidget);
      expect(find.text('Dining'), findsOneWidget);
      expect(find.text('92% of ₹10,000'), findsOneWidget);
      expect(find.text('Pizza Palace'), findsOneWidget);
      expect(find.text('Dining | Today 7:30 PM'), findsOneWidget);
      expect(find.text('+₹85,000'), findsOneWidget);
      expect(find.textContaining('Rs '), findsNothing);
      expect(find.textContaining('May 2026'), findsNothing);
    });

    testWidgets('greeting follows the injected clock', (tester) async {
      for (final c in <(DateTime, String)>[
        (DateTime(2026, 3, 15, 5), 'Good morning,'),
        (DateTime(2026, 3, 15, 13), 'Good afternoon,'),
        (DateTime(2026, 3, 15, 18), 'Good evening,'),
        (DateTime(2026, 3, 15, 2), 'Good evening,'),
      ]) {
        await pumpAppPage(tester, '/home', const HomePage(),
            size: const Size(430, 1600), overrides: [_clock(c.$1)]);
        drainOverflow(tester);
        expect(find.text(c.$2), findsOneWidget, reason: '${c.$1}');
      }
    });

    testWidgets('loading shows skeletons, not data', (tester) async {
      await pumpAppPage(
          tester, '/home', const HomePage(scenario: MockScenario.loading),
          settle: false, overrides: [_clock()]);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(BmLoading), findsOneWidget);
      expect(find.text('Top Categories'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('empty offers to add the first expense', (tester) async {
      final router = await pumpAppPage(
          tester, '/home', const HomePage(scenario: MockScenario.empty),
          overrides: [_clock()]);
      drainOverflow(tester);
      expect(find.text('₹0'), findsWidgets);
      expect(find.text('0% used'), findsOneWidget);
      expect(find.text('No spending yet'), findsOneWidget);
      expect(find.text('No transactions yet'), findsOneWidget);
      expect(
          find.text('Add your first expense to see it here.'), findsOneWidget);
      await tester.tap(find.text('Add expense').last);
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/add-expense'), findsOneWidget);
      expect(router.canPop(), isTrue);
    });

    testWidgets('over budget: danger pill, Over by, full bar (UX-THEME-7)',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpAppPage(
          tester, '/home', const HomePage(scenario: MockScenario.overBudget),
          size: const Size(430, 1600), overrides: [_clock()]);
      drainOverflow(tester);
      expect(find.text('111% used'), findsOneWidget);
      expect(find.text('₹6,800'), findsOneWidget); // v2 hero: amount over
      expect(find.textContaining('left of'), findsNothing);
      expect(find.bySemanticsLabel('Budget used, 111 percent, over budget'),
          findsOneWidget);
      expect(find.text('Reliance Fresh'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('large text: header scrolls with the page, stat cards stack',
        (tester) async {
      await pumpAppPage(tester, '/home', const HomePage(),
          size: const Size(360, 740), textScale: 2.0, overrides: [_clock()]);
      expect(tester.takeException(), isNull);
      final income = tester.getRect(find.text('Income').first);
      final expense = tester.getRect(find.text('Expense').first);
      expect(
          expense.top, greaterThan(income.bottom - 1)); // stacked, one per row
      final before = tester.getTopLeft(find.text('Ada Lovelace')).dy;
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
      await tester.pump();
      expect(tester.getTopLeft(find.text('Ada Lovelace')).dy, lessThan(before));
    });

    testWidgets('error shows a friendly message and Retry reloads',
        (tester) async {
      await pumpAppPage(
          tester, '/home', const HomePage(scenario: MockScenario.error),
          overrides: [_clock()]);
      drainOverflow(tester);
      expect(find.byType(BmErrorState), findsOneWidget);
      expect(find.textContaining('Could not connect to the server'),
          findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byType(BmErrorState), findsOneWidget); // mock error persists
    });
  });

  group('Transactions', () {
    testWidgets('data grouped by relative day, signed INR amounts',
        (tester) async {
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: const Size(430, 1600), overrides: [_clock()]);
      drainOverflow(tester);
      expect(find.textContaining('TODAY · '), findsOneWidget);
      expect(find.textContaining('YESTERDAY · '), findsOneWidget);
      expect(
          find.textContaining('3 MAR 2026 · '), findsOneWidget); // 12 days before the 15th
      expect(find.text('−₹680'), findsOneWidget);
      expect(find.text('−₹2,340'), findsOneWidget);
      expect(find.text('+₹85,000'), findsOneWidget);
      expect(find.text('₹42,800'), findsOneWidget); // total out
      // v2: the Entries cell is gone (design shows Spent / Received only).
    });

    testWidgets('filters and search', (tester) async {
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: const Size(430, 1600), overrides: [_clock()]);
      drainOverflow(tester);

      await tester.tap(find.bySemanticsLabel('Income filter'));
      await tester.pumpAndSettle();
      expect(find.text('Salary Credit'), findsOneWidget);
      expect(find.text('Pizza Palace'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Expense filter'));
      await tester.pumpAndSettle();
      expect(find.text('Salary Credit'), findsNothing);
      expect(find.text('Pizza Palace'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('All filter'));
      await tester.enterText(find.byType(TextField), 'basket');
      await tester.pumpAndSettle();
      expect(find.text('Big Basket'), findsOneWidget);
      expect(find.text('Pizza Palace'), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No matches for “zzz”'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('More filters filter'));
      await tester.pump();
      expect(find.text('More filters is coming soon'), findsOneWidget);
    });

    testWidgets('empty / error / loading states', (tester) async {
      await pumpAppPage(tester, '/transactions',
          const TransactionsPage(scenario: MockScenario.empty),
          overrides: [_clock()]);
      drainOverflow(tester);
      expect(find.text('No transactions yet'), findsOneWidget);

      await pumpAppPage(tester, '/transactions',
          const TransactionsPage(scenario: MockScenario.error),
          overrides: [_clock()]);
      drainOverflow(tester);
      expect(find.text('Retry'), findsOneWidget);

      await pumpAppPage(tester, '/transactions',
          const TransactionsPage(scenario: MockScenario.loading),
          settle: false, overrides: [_clock()]);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(BmLoading), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('an entry saved from Add Expense shows up and adjusts totals',
        (tester) async {
      final container = ProviderContainer(overrides: [_clock()]);
      addTearDown(container.dispose);
      await container.read(expenseDraftSinkProvider).submit(ExpenseDraft(
            type: MoneyEntryType.expense,
            amount: 100,
            category: mockCategories.first,
            date: _now,
            plan: const MockPlan(id: 'none', name: 'No plan'),
            note: 'Chai',
          ));
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: const Size(430, 1600),
          overrides: [
            savedEntriesProvider
                .overrideWith((ref) => container.read(savedEntriesProvider)),
            _clock(),
          ]);
      drainOverflow(tester);
      expect(find.text('Chai'), findsOneWidget);
      expect(find.text('−₹100'), findsOneWidget);
      expect(find.text('₹42,900'), findsOneWidget);
      // v2: no Entries cell; totals are asserted above.
    });
  });
}
