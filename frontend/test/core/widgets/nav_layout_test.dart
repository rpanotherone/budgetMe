import 'package:spenticals/features/groups/presentation/pages/groups_page.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:spenticals/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:spenticals/features/categories/presentation/pages/categories_page.dart';

import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

Color? _navLabelColor(WidgetTester tester, String label) {
  final text =
      find.descendant(of: find.byType(BmBottomNav), matching: find.text(label));
  return tester.widget<Text>(text).style?.color;
}

void main() {
  setUpAll(loadRoboto);

  test('navIndexForPath', () {
    expect(navIndexForPath('/home'), 0);
    expect(navIndexForPath('/transactions'), 1);
    expect(navIndexForPath('/add-expense'), 1);
    expect(navIndexForPath('/budget-plan'), 2);
    expect(navIndexForPath('/groups'),
        -1); // Groups is not a tab (deferred module)
    expect(navIndexForPath('/profile'), 3);
    expect(navIndexForPath('/reports'), -1);
    expect(navIndexForPath('/'), -1);
  });

  test('v2 nav: Home, Activity, (+), Budget, Profile', () {
    expect(bmNavDestinations.map((d) => d.label).toList(),
        <String>['Home', 'Activity', 'Budget', 'Profile']);
    expect(bmNavDestinations.map((d) => d.spokenLabel ?? d.label).toList(),
        <String>['Home', 'Activity, transactions', 'Budget plan', 'Profile']);
    expect(bmNavAddSlot, 2);
  });

  group('active tab is derived from the route', () {
    final pages = <String, (Widget, int)>{
      '/home': (const HomePage(), 0),
      '/transactions': (const TransactionsPage(), 1),
      '/budget-plan': (const BudgetPlanPage(), 2),
      '/profile': (const ProfilePage(), 3),
    };
    for (final e in pages.entries) {
      testWidgets('${e.key} highlights tab ${e.value.$2}', (tester) async {
        await pumpAppPage(tester, e.key, e.value.$1,
            size: const Size(430, 1000));
        drainOverflow(tester);
        for (var i = 0; i < bmNavDestinations.length; i++) {
          final color = _navLabelColor(tester, bmNavDestinations[i].label);
          expect(
              color,
              i == e.value.$2
                  ? BmColors.dark.accent
                  : BmColors.dark.textSecondary,
              reason: '${bmNavDestinations[i].label} on ${e.key}');
        }
      });
    }
  });

  group('navigation and back stack', () {
    testWidgets('tabs use go (no back stack); detail screens use push',
        (tester) async {
      final router = await pumpAppPage(tester, '/home', const HomePage(),
          size: const Size(430, 1000));
      drainOverflow(tester);

      // detail: FAB -> add expense, back returns to Home
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/add-expense'), findsOneWidget);
      expect(router.canPop(), isTrue);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('Top Categories'), findsOneWidget);

      // detail: bell -> notifications (push)
      await tester.tap(find.bySemanticsLabel('Notifications'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/notifications'), findsOneWidget);
      expect(router.canPop(), isTrue);
      router.pop();
      await tester.pumpAndSettle();

      // tab: go replaces, nothing to pop back to
      await tester.tap(find.descendant(
          of: find.byType(BmBottomNav), matching: find.text('Profile')));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/profile'), findsOneWidget);
      expect(router.canPop(), isFalse);
    });

    testWidgets('Transactions FAB pushes /add-expense (FE-013)',
        (tester) async {
      final router = await pumpAppPage(
          tester, '/transactions', const TransactionsPage(),
          size: const Size(430, 1000));
      drainOverflow(tester);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/add-expense'), findsOneWidget);
      expect(router.canPop(), isTrue);
    });
  });

  group('entry points (FE-042)', () {
    testWidgets('Home bell opens Notifications (push)', (tester) async {
      final router = await pumpAppPage(tester, '/home', const HomePage(),
          size: const Size(430, 2000));
      drainOverflow(tester);
      await tester.tap(find.bySemanticsLabel('Notifications').first);
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/notifications'), findsOneWidget);
      expect(router.canPop(), isTrue);
    });

    testWidgets('Profile has a Sync status row', (tester) async {
      final router = await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2000));
      drainOverflow(tester);
      await tester.tap(find.text('Sync & backup'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/sync-status'), findsOneWidget);
      expect(router.canPop(), isTrue);
    });

    testWidgets('v2: Profile lists the module entry points',
        (tester) async {
      final router = await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2400));
      drainOverflow(tester);
      for (final t in <String>[
        'Categories',
        'Loans & EMIs',
        'Investments',
        'Groups & splits',
        'Recurring & bills',
        'Insights',
        'Reports',
        'Rules',
        'Export data',
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      await tester.tap(find.text('Rules'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/rules'), findsOneWidget);
      expect(router.canPop(), isTrue);
    });

    testWidgets('Recurring stays in Profile when unfinished controls are hidden',
        (tester) async {
      final before = showUnfinishedControls;
      showUnfinishedControls = false;
      addTearDown(() => showUnfinishedControls = before);
      await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2400));
      drainOverflow(tester);
      expect(find.text('Recurring & bills'), findsOneWidget);
    });

    testWidgets('v1 (superseded): deferred modules have no entry points',
        skip: true,
        (tester) async {
      await pumpAppPage(tester, '/home', const HomePage(),
          size: const Size(430, 2000));
      drainOverflow(tester);
      for (final t in <String>['Reports', 'Loans', 'Investments', 'Explore']) {
        expect(find.text(t), findsNothing, reason: t);
      }
      expect(find.bySemanticsLabel('See all categories'), findsNothing);
      await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2000));
      drainOverflow(tester);
      for (final t in <String>['Export data', 'Icon manager', 'Categories']) {
        expect(find.text(t), findsNothing, reason: t);
      }
    });
  });

  group('max content width (A5)', () {
    final pages = <String, Widget>{
      '/home': const HomePage(),
      '/transactions': const TransactionsPage(),
      '/profile': const ProfilePage(),
      '/budget-plan': const BudgetPlanPage(),
      '/categories': const CategoriesPage(),
      '/groups': const GroupsPage(),
    };
    for (final e in pages.entries) {
      testWidgets('${e.key} @1024px is capped at 560 and centred',
          (tester) async {
        await pumpAppPage(tester, e.key, e.value, size: const Size(1024, 900));
        drainOverflow(tester);
        final scaffold = find
            .descendant(
                of: find.byType(BmPage), matching: find.byType(Scaffold))
            .first;
        final rect = tester.getRect(scaffold);
        expect(rect.width, bmMaxContentWidth);
        expect(rect.center.dx, closeTo(512, 0.5));
      });
    }

    testWidgets('narrow screens use the full width', (tester) async {
      await pumpAppPage(tester, '/home', const HomePage(),
          size: const Size(360, 800));
      drainOverflow(tester);
      final scaffold = find
          .descendant(of: find.byType(BmPage), matching: find.byType(Scaffold))
          .first;
      expect(tester.getSize(scaffold).width, 360);
    });
  });
}
