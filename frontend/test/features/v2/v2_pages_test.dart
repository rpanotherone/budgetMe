import 'package:budgetme/core/theme/app_theme.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:budgetme/features/groups/presentation/pages/group_split_page.dart';
import 'package:budgetme/features/groups/presentation/pages/groups_page.dart';
import 'package:budgetme/features/insights/presentation/pages/insights_page.dart';
import 'package:budgetme/features/receipts/presentation/pages/receipt_page.dart';
import 'package:budgetme/features/recurring/presentation/pages/recurring_page.dart';
import 'package:budgetme/features/rules/presentation/pages/rules_page.dart';
import 'package:budgetme/features/home/presentation/pages/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  final pages = <String, (Widget, List<String>)>{
    '/recurring': (
      const RecurringPage(),
      <String>['Recurring & bills', 'Home loan EMI', 'Add recurring payment'],
    ),
    '/rules': (
      const RulesPage(),
      <String>['Rules', 'Large spend alert', 'Weekend cap'],
    ),
    '/insights': (
      const InsightsPage(),
      <String>['Insights', 'Food will cross its envelope', 'Move to Savings'],
    ),
    '/receipt': (
      const ReceiptPage(),
      <String>['Receipt', 'Big Basket', 'Use details', 'Retake'],
    ),
    '/group-split': (
      const GroupSplitPage(),
      <String>['Split expense', 'Goa trip', 'Equally', 'Save split'],
    ),
  };

  for (final e in pages.entries) {
    for (final light in <bool>[false, true]) {
      testWidgets('${e.key} renders key copy (${light ? 'light' : 'dark'})',
          (tester) async {
        await pumpAppPage(tester, e.key, e.value.$1,
            theme: light ? buildLightTheme() : buildDarkTheme());
        expect(drainOverflow(tester), 0);
        for (final t in e.value.$2) {
          expect(find.textContaining(t), findsWidgets, reason: t);
        }
      });
    }
  }

  testWidgets('group split: toggling a member rebalances the shares',
      (tester) async {
    await pumpAppPage(tester, '/group-split', const GroupSplitPage());
    expect(find.textContaining('4 of 5 people · ₹900 each'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Meera')));
    await tester.pumpAndSettle();
    expect(find.textContaining('5 of 5 people · ₹720 each'), findsOneWidget);
  });

  testWidgets('rules: switch toggles a rule', (tester) async {
    await pumpAppPage(tester, '/rules', const RulesPage());
    expect(find.bySemanticsLabel(RegExp('Weekend cap off')), findsOneWidget);
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Weekend cap on')), findsOneWidget);
  });

  testWidgets('Groups opens the split screen (push)', (tester) async {
    final router = await pumpAppPage(tester, '/groups', const GroupsPage(),
        size: const Size(430, 2400));
    drainOverflow(tester);
    await tester.tap(find.text('Split an expense'));
    await tester.pumpAndSettle();
    expect(find.text('ROUTE:/group-split'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });

  testWidgets('Home AI insight opens Insights (push)', (tester) async {
    final router = await pumpAppPage(tester, '/home', const HomePage(),
        size: const Size(430, 2000));
    drainOverflow(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^AI Insight')));
    await tester.pumpAndSettle();
    expect(find.text('ROUTE:/insights'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });

  testWidgets('centre + in the bottom nav opens Add expense', (tester) async {
    final router = await pumpAppPage(tester, '/home', const HomePage(),
        size: const Size(430, 1000));
    drainOverflow(tester);
    await tester.tap(find.descendant(
        of: find.byType(BmBottomNav),
        matching: find.byType(FloatingActionButton)));
    await tester.pumpAndSettle();
    expect(find.text('ROUTE:/add-expense'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });
}
