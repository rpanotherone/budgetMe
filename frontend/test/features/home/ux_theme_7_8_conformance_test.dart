import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/home_fakes.dart';
import '../../support/page_harness.dart';
import '../../support/transactions_fakes.dart';

/// Conformance with the approved UX-THEME-7 (Home) and UX-THEME-8 (Transactions) frames.
void main() {
  setUpAll(loadRoboto);
  final overrides = [
    clockProvider.overrideWithValue(() => DateTime(2026, 3, 15, 9, 30)),
  ];

  group('UX-THEME-7 Home', () {
    final home = <Override>[
      ...overrides,
      ...homeOverrides(StaticDashboardRepository(sampleDashboard())),
    ];

    testWidgets('summary + stat cards sit in the fixed header (do not scroll)',
        (tester) async {
      await pumpAppPage(tester, '/home', const HomePage(),
          size: const Size(430, 900), overrides: home);
      drainOverflow(tester);
      final summary = tester.getTopLeft(find.text('March 2026 Budget')).dy;
      final scrollView = find.byType(SingleChildScrollView);
      expect(scrollView, findsOneWidget);
      final scrollTop = tester.getTopLeft(scrollView).dy;
      expect(summary, lessThan(scrollTop),
          reason: 'the budget card is above the scrolling body');
    });

    testWidgets('above 1.3x text the whole page scrolls (header included)',
        (tester) async {
      await pumpAppPage(tester, '/home', const HomePage(),
          size: const Size(430, 900), textScale: 1.5, overrides: home);
      drainOverflow(tester);
      final scrollTop =
          tester.getTopLeft(find.byType(SingleChildScrollView)).dy;
      expect(tester.getTopLeft(find.text('March 2026 Budget')).dy,
          greaterThan(scrollTop));
      // stat cards stack one per row at 1.5x
      expect(tester.getTopLeft(find.text('Expense').first).dy,
          greaterThan(tester.getTopLeft(find.text('Income').first).dy + 20));
    });

    testWidgets('Top Categories has a See all, sections have headers',
        (tester) async {
      await pumpAppPage(tester, '/home', const HomePage(),
          size: const Size(430, 1600), overrides: home);
      drainOverflow(tester);
      expect(find.bySemanticsLabel('See all budget plans'), findsOneWidget);
      expect(find.bySemanticsLabel('See all transactions'), findsOneWidget);
    });
  });

  group('UX-THEME-8 Transactions', () {
    testWidgets('no results: quoted query copy and Clear filters resets',
        (tester) async {
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: const Size(430, 1600), overrides: overrides);
      drainOverflow(tester);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('No matches for “zzz”'), findsOneWidget);
      expect(find.text('Try a different word or clear the filters.'),
          findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('Clear filters'), findsNothing);
      expect(find.text('Pizza Palace'), findsOneWidget);
    });

    testWidgets('empty: approved copy and Add expense action', (tester) async {
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          overrides: [...overrides, ...transactionsOverrides(seeded: false)]);
      drainOverflow(tester);
      expect(
          find.text('Add your first expense to see it here.'), findsOneWidget);
      expect(find.text('Add expense'), findsWidgets);
    });
    testWidgets(
        'rows are grouped by day and show no fake Receipt / Recurring / Verified tags',
        (tester) async {
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: const Size(430, 1600), overrides: overrides);
      drainOverflow(tester);
      expect(find.text('Receipt'), findsNothing);
      expect(find.text('Recurring'), findsOneWidget); // the bottom tab only
      expect(find.text('Verified'), findsNothing);
      expect(find.textContaining('TODAY · '), findsOneWidget);
      expect(find.textContaining('YESTERDAY · '), findsOneWidget);
    });

    testWidgets('totals stack at 1.5x text', (tester) async {
      await pumpAppPage(tester, '/transactions', const TransactionsPage(),
          size: const Size(430, 1600), textScale: 1.5, overrides: overrides);
      drainOverflow(tester);
      expect(tester.getTopLeft(find.text('Received')).dy,
          greaterThan(tester.getTopLeft(find.text('Spent')).dy + 20));
    });
  });
}
