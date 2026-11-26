import 'package:budgetme/features/transactions/presentation/pages/transactions_page.dart';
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
import 'package:budgetme/features/loans/data/loans_repository.dart';
import 'package:budgetme/features/loans/presentation/pages/loans_page.dart';
import 'package:budgetme/core/mock/v2_mock_repositories.dart';
import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/features/users/presentation/pages/profile_page.dart';

import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  final pages = <String, (Widget, List<String>)>{
    '/recurring': (
      const RecurringPage(),
      <String>['Recurring & bills', 'HDFC home loan EMI', 'Add recurring payment'],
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

  testWidgets('loans: list comes from the loans repository', (tester) async {
    await pumpAppPage(tester, '/loans', const LoansPage(),
        size: const Size(430, 2000),
        overrides: [loansRepositoryProvider.overrideWithValue(_OneLoan())]);
    drainOverflow(tester);
    expect(find.text('Test Loan'), findsWidgets); // row + Next EMIs
    expect(find.text('Ramesh friend'), findsNothing);
    expect(find.text('₹1,000'), findsWidgets); // outstanding card total
  });

  testWidgets('loans (v2): total outstanding card and per-loan progress',
      (tester) async {
    await pumpAppPage(tester, '/loans', const LoansPage(),
        size: const Size(430, 2400));
    drainOverflow(tester);
    expect(find.text('Total outstanding'), findsOneWidget);
    // R3-1: 16,10,000 + 2,32,000 + 25,000 + 12,500 (lent money excluded).
    expect(find.text('₹18,79,500'), findsWidgets);
    expect(find.text('₹2,22,500'), findsNothing);
    // 15,000 + 7,400 = 22,400 of 68,000 income.
    expect(find.textContaining('EMIs this month ₹22,400 · 33% of income'),
        findsOneWidget);
    expect(find.text('Paid 38 of 240 EMIs'), findsWidgets);
    expect(find.text('₹18,000'), findsOneWidget); // owed to me, computed
    expect(find.text('Next EMIs'.toUpperCase()), findsOneWidget); // EMI card kept
    expect(find.text('Record Repayment'), findsOneWidget);
  });

  testWidgets('R3-2: Recurring EMIs equal the Loans EMIs (one mock source)',
      (tester) async {
    await pumpAppPage(tester, '/recurring', const RecurringPage(),
        size: const Size(430, 1600));
    drainOverflow(tester);
    for (final l in mockLoans.where((l) => !l.lent && l.emi > 0)) {
      expect(find.text('${l.name} EMI'), findsOneWidget, reason: l.name);
    }
    expect(find.text('₹15,000'), findsOneWidget);
    expect(find.text('₹7,400'), findsOneWidget);
    expect(find.text('₹22,500'), findsNothing);
  });

  testWidgets('receipt: Use details on a deep link (empty stack) goes Home',
      (tester) async {
    await pumpAppPage(tester, '/receipt', const ReceiptPage());
    await tester.tap(find.text('Use details'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('ROUTE:/home'), findsOneWidget);
  });

  testWidgets('group split: no one selected shows a warning, not balanced',
      (tester) async {
    await pumpAppPage(tester, '/group-split', const GroupSplitPage());
    for (final n in <String>['You', 'Riya', 'Sahil', 'Vikram']) {
      await tester.tap(find.bySemanticsLabel(RegExp('^$n,')));
      await tester.pumpAndSettle();
    }
    expect(
        find.text('Select at least one person to split with'), findsOneWidget);
    expect(find.textContaining('balanced'), findsNothing);
  });

  testWidgets('R2-2: remainder goes to the first TICKED member',
      (tester) async {
    // ₹1,000 over Riya, Sahil, Vikram (You unticked): 333 each, the ₹1 goes to Riya, not You.
    await pumpAppPage(tester, '/group-split', const GroupSplitPage(),
        overrides: [
          groupSplitRepositoryProvider.overrideWithValue(_OddSplit4()),
        ]);
    await tester.tap(find.bySemanticsLabel(RegExp('^You,')));
    await tester.pumpAndSettle();
    expect(find.textContaining('(+₹1 to Riya) · balanced'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^You, share —')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Riya, share ₹334')), findsOneWidget);
  });

  testWidgets('group split: rounding remainder goes to the payer',
      (tester) async {
    await pumpAppPage(tester, '/group-split', const GroupSplitPage(),
        overrides: [
          groupSplitRepositoryProvider.overrideWithValue(_OddSplit()),
        ]);
    expect(find.textContaining('₹333 each (+₹1 to You) · balanced'),
        findsOneWidget);
    expect(find.text('₹334'), findsOneWidget);
    expect(find.text('₹333'), findsNWidgets(2));
  });

  for (final e in <String, Widget>{
    '/home': const HomePage(),
    '/profile': const ProfilePage(),
    '/transactions': const TransactionsPage(),
  }.entries) {
    testWidgets('${e.key}: dark small text avoids textTertiary, passes 4.5:1',
        (tester) async {
      await pumpAppPage(tester, e.key, e.value, size: const Size(430, 2000));
      drainOverflow(tester);
      const c = BmColors.dark;
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        final color = t.style?.color;
        if (color == null || (t.style?.fontSize ?? 14) > 13) continue;
        expect(color, isNot(c.textTertiary), reason: t.data);
      }
      final worstBg = Color.alphaBlend(c.cardHigh, c.surface);
      expect(BmColors.contrastRatio(c.textSecondary, worstBg),
          greaterThanOrEqualTo(4.5));
    });
  }
}

class _OneLoan implements LoansRepository {
  @override
  Future<List<Loan>> activeLoans() async => const <Loan>[
        Loan(
            name: 'Test Loan',
            detail: '1% | 2 EMIs left',
            outstanding: 1000,
            emi: 500,
            dueInDays: 2,
            icon: Icons.account_balance_rounded,
            tone: BmTone.danger),
      ];
}

class _OddSplit4 implements GroupSplitRepository {
  @override
  Future<SplitDraft> draft() async => const SplitDraft(
        group: 'Test',
        title: 'Snacks',
        amount: 1000,
        paidBy: 'you',
        members: <SplitMember>[
          SplitMember('A', 'You'),
          SplitMember('R', 'Riya'),
          SplitMember('S', 'Sahil'),
          SplitMember('V', 'Vikram'),
        ],
      );
}

class _OddSplit implements GroupSplitRepository {
  @override
  Future<SplitDraft> draft() async => const SplitDraft(
        group: 'Test',
        title: 'Snacks',
        amount: 1000,
        paidBy: 'you',
        members: <SplitMember>[
          SplitMember('A', 'You'),
          SplitMember('R', 'Riya'),
          SplitMember('S', 'Sahil'),
        ],
      );
}
