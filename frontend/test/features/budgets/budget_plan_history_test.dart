import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/auth_fakes.dart';
import '../../support/categories_fakes.dart';
import '../../support/groups_fakes.dart';
import '../../support/page_harness.dart';
import '../../support/plans_fakes.dart';

/// FE-078 (kept): the wizard step is a history entry (?step=...) on the single /budget-plan route, so browser Back
/// (which bypasses PopScope) returns to the previous step, with the allocations kept. There is no route per step.
void main() {
  setUpAll(loadRoboto);

  // Mirrors lib/app/router.dart's /budget-plan route.
  GoRouter router() => GoRouter(
        initialLocation: '/budget-plan',
        routes: <RouteBase>[
          GoRoute(
            path: '/budget-plan',
            builder: (c, s) =>
                BudgetPlanPage(step: s.uri.queryParameters['step']),
          ),
        ],
      );

  Future<GoRouter> open(WidgetTester tester, [String? at]) async {
    tester.view.physicalSize = const Size(430, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final r = router();
    if (at != null) r.go(at);
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        authSessionControllerProvider.overrideWith(() => FakeSession()),
        secureStorageProvider.overrideWithValue(FakeSecureStorage()),
        clockProvider.overrideWithValue(() => DateTime(2026, 10, 13, 9)),
        ...groupsOverrides(),
        ...categoriesOverrides(),
        ...plansOverrides(),
      ],
      child: MaterialApp.router(theme: buildDarkTheme(), routerConfig: r),
    ));
    await tester.pumpAndSettle();
    drainOverflow(tester);
    return r;
  }

  String loc(GoRouter r) =>
      r.routerDelegate.currentConfiguration.uri.toString();

  testWidgets('each step puts ?step= in the URL; history back returns',
      (tester) async {
    final r = await open(tester);
    expect(loc(r), '/budget-plan');
    await tester.tap(find.text('Edit plan').first);
    await tester.pumpAndSettle();
    expect(loc(r), '/budget-plan?step=details');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(loc(r), '/budget-plan?step=allocate');
    await tester
        .tap(find.bySemanticsLabel(RegExp('^Edit Dining out allocation')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '12345');
    await tester.tap(find.bySemanticsLabel('90%'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue to Review'));
    await tester.pumpAndSettle();
    expect(loc(r), '/budget-plan?step=review');
    expect(find.text('Save plan'), findsOneWidget);
    // Simulate browser Back: the history entry becomes ?step=allocate again.
    r.go('/budget-plan?step=allocate');
    await tester.pumpAndSettle();
    expect(find.text('Category allocations'), findsOneWidget);
    expect(find.text('Save plan'), findsNothing);
    expect(find.textContaining('/ ₹12,345'), findsOneWidget);
    expect(find.text('Alert at 90%'), findsNWidgets(2)); // Dining + Housing
    // and again, to Details
    r.go('/budget-plan?step=details');
    await tester.pumpAndSettle();
    expect(find.text('Plan details'), findsOneWidget);
  });

  testWidgets('footer Back updates the URL and keeps data', (tester) async {
    final r = await open(tester);
    await tester.tap(find.text('Edit plan').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue to Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(loc(r), '/budget-plan?step=allocate');
    expect(find.textContaining('/ ₹10,000'), findsWidgets);
  });

  testWidgets('Save and Cancel return the URL to /budget-plan',
      (tester) async {
    final r = await open(tester);
    await tester.tap(find.text('Edit plan').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(loc(r), '/budget-plan');
    await tester.tap(find.text('Edit plan').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue to Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save plan'));
    await tester.pumpAndSettle();
    expect(loc(r), '/budget-plan');
    expect(find.text('Plan saved.'), findsOneWidget);
  });

  testWidgets('reload on ?step=review has no draft: the plan is shown; nav stays',
      (tester) async {
    final r = await open(tester, '/budget-plan?step=review');
    expect(find.text('Save plan'), findsNothing);
    expect(find.text('64% allocated'), findsOneWidget);
    expect(loc(r), '/budget-plan');
    expect(find.byType(BmBottomNav), findsOneWidget);
  });
}
