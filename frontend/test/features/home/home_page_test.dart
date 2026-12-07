import 'dart:async';

import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/budgets/data/mock_plans_repository.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/categories/data/mock_categories_repository.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/mock_groups_repository.dart';
import 'package:spenticals/features/home/application/dashboard_providers.dart';
import 'package:spenticals/features/home/data/dashboard_failure.dart';
import 'package:spenticals/features/home/data/dashboard_models.dart';
import 'package:spenticals/features/home/data/dashboard_repository.dart';
import 'package:spenticals/features/home/data/mock_dashboard_repository.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/budgets/application/plans_providers.dart';
import 'package:spenticals/features/transactions/data/mock_transactions_repository.dart';
import 'package:spenticals/features/transactions/presentation/widgets/transaction_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/categories_fakes.dart';
import '../../support/groups_fakes.dart';
import '../../support/home_fakes.dart';
import '../../support/page_harness.dart';
import '../../support/plans_fakes.dart';
import '../../support/transactions_fakes.dart';

final _now = DateTime(2026, 3, 15, 9, 30); // a Sunday morning
const _big = Size(430, 1700);

Override _clock([DateTime? t]) =>
    clockProvider.overrideWithValue(() => t ?? _now);

Future<GoRouter> _pump(
  WidgetTester tester, {
  DashboardRepository? repo,
  List<Override> extra = const <Override>[],
  Size size = _big,
  double textScale = 1.0,
  bool settle = true,
}) async {
  final router = await pumpAppPage(
    tester,
    '/home',
    const HomePage(),
    size: size,
    textScale: textScale,
    settle: settle,
    overrides: <Override>[
      _clock(),
      ...homeOverrides(repo ?? StaticDashboardRepository(sampleDashboard())),
      ...extra,
    ],
  );
  drainOverflow(tester);
  return router;
}

Override _group(String id) =>
    selectedGroupIdProvider.overrideWith(() => PickedGroup(id));

/// The location on top of the stack (a `push` is an imperative match, so `currentConfiguration.uri` still names the
/// page below it).
String _location(GoRouter r) {
  final config = r.routerDelegate.currentConfiguration;
  final last = config.last;
  return last is ImperativeRouteMatch
      ? last.matches.uri.toString()
      : config.uri.toString();
}

void main() {
  setUpAll(loadRoboto);

  group('data from the dashboard API', () {
    testWidgets('budget card, stat cards, categories, alerts and recent rows',
        (tester) async {
      final repo = StaticDashboardRepository(sampleDashboard());
      await _pump(tester, repo: repo);

      // the request: current group, current month from the app clock
      expect(repo.requests.single, ('g-personal', const PlanMonth(2026, 3)));

      expect(find.text('Good morning,'), findsOneWidget);
      expect(find.text('Ada Lovelace'), findsOneWidget);

      // budget card (exact paise)
      expect(find.text('March 2026 Budget'), findsOneWidget);
      expect(find.text('₹31,400'), findsOneWidget); // remaining is the hero
      expect(find.text('left of ₹60,000 · ₹28,600 spent'), findsOneWidget);
      expect(find.text('48% used'), findsOneWidget);
      expect(find.text('On track'), findsOneWidget);

      // income / expense / net (the fake Savings card is gone)
      expect(find.text('Income'), findsNWidgets(2)); // card + quick action
      expect(find.text('Expense'), findsNWidgets(2));
      expect(find.text('Net'), findsOneWidget);
      expect(find.text('Savings'), findsNothing);
      expect(find.text('₹85,000'), findsOneWidget);
      expect(find.text('₹4,820'), findsOneWidget);
      expect(find.text('₹80,180'), findsOneWidget);

      // top categories: a budgeted row and an unbudgeted row (no bar)
      expect(find.text('Top Categories'), findsOneWidget);
      expect(find.text('Groceries'), findsOneWidget);
      expect(find.text('₹850'), findsOneWidget);
      expect(find.text('85% of ₹1,000'), findsOneWidget);
      expect(find.text('Travel'), findsOneWidget);
      expect(find.text('₹99.99'), findsOneWidget);
      expect(find.text('No budget set'), findsOneWidget);
      expect(find.bySemanticsLabel('Groceries budget used, 85 percent'),
          findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Travel budget used')), findsNothing);

      // alerts
      expect(find.text('Budget alerts'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
      expect(find.text('Over budget by ₹400'), findsOneWidget);
      expect(find.text('₹8,900 of ₹8,500'), findsOneWidget);

      // recent rows (real transactions)
      expect(find.text('Recent Transactions'), findsOneWidget);
      expect(find.text('Pizza Palace'), findsOneWidget);
      expect(find.text('Dining out | Today'), findsOneWidget);
      expect(find.text('−₹680'), findsOneWidget);
      expect(find.text('Salary credit'), findsOneWidget);
      expect(find.text('Salary | 3 Mar 2026'), findsOneWidget);
      expect(find.text('+₹85,000'), findsOneWidget);
    });

    testWidgets('no fake numbers or AI Insight card remain', (tester) async {
      await _pump(tester);
      expect(find.textContaining('AI Insight'), findsNothing);
      expect(find.textContaining('above last month'), findsNothing);
      expect(find.text('₹17,200'), findsNothing);
      expect(find.text('Reliance Fresh'), findsNothing);
      expect(find.textContaining('Rs '), findsNothing);
    });

    testWidgets('the default harness derives the dashboard from the doubles',
        (tester) async {
      // No StaticDashboardRepository: MockDashboardRepository reads the seeded transactions and plan.
      await pumpAppPage(tester, '/home', const HomePage(),
          size: _big, overrides: <Override>[_clock()]);
      drainOverflow(tester);
      expect(find.text('₹4,820'), findsOneWidget); // expense of the month
      expect(find.text('₹80,180'), findsOneWidget); // net
      expect(find.text('₹31,400'), findsOneWidget); // plan: 60,000 - 28,600
      // top categories rolled up from the transactions, biggest first
      final groceries = tester.getTopLeft(find.text('Groceries')).dy;
      final housing = tester.getTopLeft(find.text('Housing & rent')).dy;
      expect(groceries, lessThan(housing));
      // alerts: Transport is OVER, Dining out is NEARING; OVER first
      expect(find.text('Over budget by ₹400'), findsOneWidget);
      expect(find.text('92% used (alert at 80%)'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Over budget by ₹400')).dy,
          lessThan(tester.getTopLeft(find.text('92% used (alert at 80%)')).dy));
    });

    for (final c in <(DateTime, String)>[
      (DateTime(2026, 3, 15, 5), 'Good morning,'),
      (DateTime(2026, 3, 15, 13), 'Good afternoon,'),
      (DateTime(2026, 3, 15, 18), 'Good evening,'),
      (DateTime(2026, 3, 15, 2), 'Good evening,'),
    ]) {
      testWidgets('greeting follows the injected clock: ${c.$1.hour}h',
          (tester) async {
        await _pump(tester, extra: <Override>[_clock(c.$1)]);
        expect(find.text(c.$2), findsOneWidget);
      });
    }

    testWidgets('the month follows the clock (a new month asks for it)',
        (tester) async {
      final repo = StaticDashboardRepository(
          sampleDashboard(month: const PlanMonth(2027, 1)));
      await _pump(tester,
          repo: repo, extra: <Override>[_clock(DateTime(2027, 1, 2, 9))]);
      expect(repo.requests.single.$2, const PlanMonth(2027, 1));
      expect(find.text('January 2027 Budget'), findsOneWidget);
    });
  });

  group('budget card states', () {
    testWidgets('nearing: amber chip and the hero stays the remaining amount',
        (tester) async {
      await _pump(
        tester,
        repo: StaticDashboardRepository(sampleDashboard(
          budget: const DashboardBudget(
            planId: 'p1',
            planName: 'P',
            totalPaise: 1000000,
            spentPaise: 850000,
            remainingPaise: 150000,
            percentUsed: 85,
            status: BudgetStatus.nearing,
          ),
        )),
      );
      expect(find.text('₹1,500'), findsOneWidget);
      expect(find.text('85% used'), findsOneWidget);
      expect(find.text('Nearing limit'), findsOneWidget);
    });

    testWidgets('over budget: danger chip, over amount, full bar',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        repo: StaticDashboardRepository(sampleDashboard(
          budget: const DashboardBudget(
            planId: 'p1',
            planName: 'P',
            totalPaise: 6000000,
            spentPaise: 6680000,
            remainingPaise: -680000,
            percentUsed: 111.33,
            status: BudgetStatus.over,
          ),
        )),
      );
      expect(find.text('₹6,800'), findsOneWidget);
      expect(find.text('over ₹60,000 · ₹66,800 spent'), findsOneWidget);
      expect(find.textContaining('left of'), findsNothing);
      expect(find.text('111% used'), findsOneWidget);
      expect(find.text('Over budget'), findsOneWidget);
      expect(find.bySemanticsLabel('Budget used, 111 percent, over budget'),
          findsOneWidget);
      handle.dispose();
    });

    testWidgets('no plan: Create plan call to action opens the Budget tab',
        (tester) async {
      final router = await _pump(tester,
          repo: StaticDashboardRepository(
              sampleDashboard(budget: null, alerts: const [])));
      expect(find.text('No budget plan yet'), findsOneWidget);
      expect(find.text('March 2026 Budget'), findsOneWidget);
      expect(find.textContaining('% used'), findsNothing);
      expect(find.text('Budget alerts'), findsNothing);
      // the totals of the month are still real
      expect(find.text('₹4,820'), findsOneWidget);
      await tester.tap(find.text('Create plan'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/budget-plan'), findsOneWidget);
      expect(_location(router), '/budget-plan');
    });

    testWidgets('a plan total of 0 has no percent and no crash',
        (tester) async {
      await _pump(
        tester,
        repo: StaticDashboardRepository(sampleDashboard(
          budget: const DashboardBudget(
            planId: 'p1',
            planName: 'P',
            totalPaise: 0,
            spentPaise: 0,
            remainingPaise: 0,
            status: BudgetStatus.ok,
          ),
        )),
      );
      expect(find.text('0% used'), findsOneWidget);
      expect(find.text('left of ₹0 · ₹0 spent'), findsOneWidget);
    });

    testWidgets('negative net is red-signed with a true minus', (tester) async {
      await _pump(
        tester,
        repo: StaticDashboardRepository(sampleDashboard(
          totals: const DashboardTotals(
              incomePaise: 0, expensePaise: 125050, netPaise: -125050),
        )),
      );
      expect(find.text('−₹1,250.50'), findsOneWidget);
    });
  });

  group('sections', () {
    testWidgets('alerts section is hidden when there are none',
        (tester) async {
      await _pump(tester,
          repo: StaticDashboardRepository(sampleDashboard(alerts: const [])));
      expect(find.text('Budget alerts'), findsNothing);
      expect(find.text('Over budget by ₹400'), findsNothing);
    });

    testWidgets('NEARING alert row shows the percent and its own threshold',
        (tester) async {
      await _pump(
        tester,
        repo: StaticDashboardRepository(sampleDashboard(alerts: const [
          DashboardCategory(
            categoryId: 'c',
            categoryName: 'Dining out',
            spentPaise: 92000,
            allocatedPaise: 100000,
            percentUsed: 92,
            alertThresholdPct: 90,
            status: BudgetStatus.nearing,
          ),
        ])),
      );
      expect(find.text('92% used (alert at 90%)'), findsOneWidget);
      expect(find.text('₹920 of ₹1,000'), findsOneWidget);
    });

    testWidgets('an alert row opens the Budget tab', (tester) async {
      final router = await _pump(tester);
      await tester.tap(find.text('Transport'));
      await tester.pumpAndSettle();
      expect(_location(router), '/budget-plan');
    });

    testWidgets('See all go to the Budget tab and to Activity',
        (tester) async {
      final router = await _pump(tester);
      await tester.tap(find.bySemanticsLabel('See all budget plans'));
      await tester.pumpAndSettle();
      expect(_location(router), '/budget-plan');
      router.go('/home');
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('See all transactions'));
      await tester.pumpAndSettle();
      expect(_location(router), '/transactions');
    });

    testWidgets('empty month: guidance and one Add expense action',
        (tester) async {
      final router = await _pump(
        tester,
        repo: StaticDashboardRepository(sampleDashboard(
          totals: DashboardTotals.zero,
          budget: null,
          top: const [],
          alerts: const [],
          recent: const [],
        )),
      );
      expect(find.text('₹0'), findsNWidgets(3));
      expect(find.text('No spending yet'), findsOneWidget);
      expect(
          find.text(
              'Your top categories for March 2026 appear here once you add expenses.'),
          findsOneWidget);
      expect(find.text('No transactions yet'), findsOneWidget);
      expect(find.text('Add your first expense to see it here.'), findsOneWidget);
      await tester.tap(find.text('Add expense'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/add-expense'), findsOneWidget);
      expect(router.canPop(), isTrue);
    });

    testWidgets('a recent row opens the same detail sheet as Activity',
        (tester) async {
      await _pump(tester);
      await tester.tap(find.text('Pizza Palace'));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionSheet), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
    });

    testWidgets('non-personal groups name who added the row', (tester) async {
      await _pump(tester, extra: <Override>[_group('g-family')]);
      expect(find.textContaining('| by Ada'), findsWidgets);
    });
  });

  group('quick actions', () {
    testWidgets('Expense and Income open Add expense with the type preset',
        (tester) async {
      final router = await _pump(tester);
      await tester.tap(find.text('Expense').last);
      await tester.pumpAndSettle();
      expect(_location(router), '/add-expense?type=expense');
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Income').last);
      await tester.pumpAndSettle();
      expect(_location(router), '/add-expense?type=income');
    });

    testWidgets('Split and Bills are disabled "Coming soon", no navigation',
        (tester) async {
      final handle = tester.ensureSemantics();
      final router = await _pump(tester);
      expect(find.text('Coming soon'), findsNWidgets(2));
      for (final l in <String>['Split, coming soon', 'Bills, coming soon']) {
        final node = tester.getSemantics(find.bySemanticsLabel(l));
        // disabled: present but without a tap action
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse,
            reason: l);
      }
      await tester.tap(find.text('Split'));
      await tester.tap(find.text('Bills'));
      await tester.pumpAndSettle();
      expect(_location(router), '/home');
      expect(find.textContaining('ROUTE:'), findsNothing);
      handle.dispose();
    });
  });

  group('roles', () {
    testWidgets('VIEWER: read only, no Create plan, quick actions disabled',
        (tester) async {
      await _pump(
        tester,
        repo: StaticDashboardRepository(sampleDashboard(
          budget: null,
          alerts: const [],
          recent: [dashTxn(canModify: false, groupId: 'g-flat')],
        )),
        extra: <Override>[_group('g-flat')],
      );
      expect(find.text('Create plan'), findsNothing);
      expect(find.text('There is no budget plan for March 2026 yet.'),
          findsOneWidget);
      expect(find.text('View only'), findsNWidgets(2));
      await tester.tap(find.text('Expense').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('ROUTE:'), findsNothing);
      // the row sheet has no Edit / Delete (canModify false)
      await tester.tap(find.text('Pizza Palace'));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionSheet), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('VIEWER with no transactions: no Add expense action',
        (tester) async {
      await _pump(
        tester,
        repo: StaticDashboardRepository(sampleDashboard(
            recent: const [], top: const [], alerts: const [])),
        extra: <Override>[_group('g-flat')],
      );
      expect(find.text('No transactions yet'), findsOneWidget);
      expect(find.textContaining('Nothing has been added to'), findsOneWidget);
      expect(find.text('Add expense'), findsNothing);
    });

    testWidgets('EDITOR can create a plan and add transactions',
        (tester) async {
      await _pump(
        tester,
        repo: StaticDashboardRepository(
            sampleDashboard(budget: null, alerts: const [])),
        extra: <Override>[_group('g-business')],
      );
      expect(find.text('Create plan'), findsOneWidget);
      expect(find.text('View only'), findsNothing);
    });
  });

  group('loading, error, no group, refresh', () {
    testWidgets('loading shows skeletons, not data', (tester) async {
      final repo = StaticDashboardRepository(sampleDashboard())
        ..gate = Completer<void>();
      await _pump(tester, repo: repo, settle: false);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Top Categories'), findsNothing);
      expect(find.text('Ada Lovelace'), findsOneWidget); // header is there
      repo.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Top Categories'), findsOneWidget);
    });

    testWidgets('error shows the message; Retry reloads and recovers',
        (tester) async {
      final repo = StaticDashboardRepository(sampleDashboard(),
          failure: const DashboardUnavailableFailure(
              'Could not connect to the server.'));
      await _pump(tester, repo: repo);
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('Could not connect to the server.'), findsOneWidget);
      expect(find.text('Top Categories'), findsNothing);
      repo.failure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(repo.loads, 2);
      expect(find.text('Something went wrong'), findsNothing);
      expect(find.text('Top Categories'), findsOneWidget);
    });

    testWidgets('404 Group not found: selection resets and a snack explains',
        (tester) async {
      final repo = StaticDashboardRepository(sampleDashboard(),
          failure: const DashboardNotFoundFailure('Group not found'));
      await _pump(tester, repo: repo, extra: <Override>[_group('g-family')]);
      expect(find.text('That group is no longer available to you.'),
          findsOneWidget);
      final container = ProviderScope.containerOf(
          tester.element(find.byType(HomePage)));
      expect(container.read(selectedGroupIdProvider), isNull);
    });

    testWidgets('no group at all: the same error state as other modules',
        (tester) async {
      await _pump(tester,
          extra: groupsOverrides(MockGroupsRepository(groups: const [])));
      expect(find.text('You are not in any group yet.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Top Categories'), findsNothing);
    });

    testWidgets('pull to refresh loads the dashboard again', (tester) async {
      final repo = StaticDashboardRepository(sampleDashboard());
      await _pump(tester, repo: repo);
      expect(repo.loads, 1);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 400));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(repo.loads, 2);
      expect(find.text('Top Categories'), findsOneWidget);
    });

    testWidgets('large text: header scrolls with the page, stat cards stack',
        (tester) async {
      await _pump(tester, size: const Size(360, 740), textScale: 2.0);
      expect(tester.takeException(), isNull);
      final income = tester.getRect(find.text('Income').first);
      final expense = tester.getRect(find.text('Expense').first);
      expect(expense.top, greaterThan(income.bottom - 1));
      final before = tester.getTopLeft(find.text('Ada Lovelace')).dy;
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
      await tester.pump();
      expect(tester.getTopLeft(find.text('Ada Lovelace')).dy, lessThan(before));
    });
  });

  group('the dashboard reloads after writes', () {
    testWidgets('deleting a transaction from the Home sheet updates Home',
        (tester) async {
      await pumpAppPage(tester, '/home', const HomePage(),
          size: _big, overrides: <Override>[_clock()]);
      drainOverflow(tester);
      expect(find.text('Pizza Palace'), findsOneWidget);
      expect(find.text('₹4,820'), findsOneWidget);
      await tester.tap(find.text('Pizza Palace'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete').last);
      await tester.pumpAndSettle();
      expect(find.text('Transaction deleted'), findsOneWidget);
      expect(find.text('Pizza Palace'), findsNothing);
      expect(find.text('₹4,820'), findsNothing);
      expect(find.text('₹4,140'), findsOneWidget); // 4,820 - 680
    });

    testWidgets('editing a transaction from the Home sheet updates Home',
        (tester) async {
      await pumpAppPage(tester, '/home', const HomePage(),
          size: _big, overrides: <Override>[_clock()]);
      drainOverflow(tester);
      await tester.tap(find.text('Pizza Palace'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find
              .descendant(
                  of: find.byType(TransactionSheet),
                  matching: find.byType(TextField))
              .at(0),
          '720.50');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Transaction updated'), findsOneWidget);
      expect(find.text('−₹720.50'), findsOneWidget);
      expect(find.text('₹4,860.50'), findsOneWidget); // 4,820 - 680 + 720.50
    });

    testWidgets('refreshPlans (plan save, archive, delete) reloads the dashboard',
        (tester) async {
      final repo = StaticDashboardRepository(sampleDashboard());
      late WidgetRef captured;
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          dashboardRepositoryProvider.overrideWithValue(repo)
        ],
        child: MaterialApp(
          home: Consumer(builder: (context, ref, _) {
            captured = ref;
            ref.watch(dashboardProvider(
                const DashboardKey('g', PlanMonth(2026, 3))));
            return const SizedBox();
          }),
        ),
      ));
      await tester.pumpAndSettle();
      expect(repo.loads, 1);
      refreshPlans(captured);
      await tester.pumpAndSettle();
      expect(repo.loads, 2);
    });
  });

  group('derived dashboard keeps the Budget tab and Home in step', () {
    testWidgets('a plan without spend shows the full total as remaining',
        (tester) async {
      final cats = MockCategoriesRepository();
      final txns = MockTransactionsRepository(categories: cats)
        ..today = DateTime(2026, 3, 15);
      final plans = MockPlansRepository(
          seedMonth: const PlanMonth(2026, 3),
          spentPaise: <String, int>{},
          categories: cats);
      await pumpAppPage(tester, '/home', const HomePage(),
          size: _big,
          overrides: <Override>[
            _clock(),
            ...categoriesOverrides(cats),
            ...transactionsOverrides(repo: txns),
            ...plansOverrides(plans),
          ]);
      drainOverflow(tester);
      expect(find.text('₹60,000'), findsWidgets);
      expect(find.text('0% used'), findsOneWidget);
      expect(find.text('Budget alerts'), findsNothing);
    });

    test('MockDashboardRepository: month without a plan has no budget', () async {
      final cats = MockCategoriesRepository();
      final repo = MockDashboardRepository(
        transactions: MockTransactionsRepository(categories: cats),
        plans: MockPlansRepository(seeded: false, categories: cats),
        categories: cats,
      );
      final d = await repo.load('g-personal', month: const PlanMonth(2026, 3));
      expect(d.budget, isNull);
      expect(d.alerts, isEmpty);
      expect(d.totals.netPaise, 0);
    });
  });
}
