import 'package:budgetme/core/security/secure_storage_provider.dart';
import 'package:budgetme/core/theme/app_theme.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:budgetme/features/auth/application/auth_session_controller.dart';
import 'package:budgetme/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:budgetme/features/categories/data/mock_categories.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/auth_fakes.dart';
import '../../support/page_harness.dart';

/// FE-078: the Review step is a history entry (?step=review) on the single /budget-plan route, so browser Back
/// (which bypasses PopScope) returns to Allocate, with the allocations kept.
void main() {
  setUpAll(loadRoboto);

  final custom = <PlanAllocation>[
    PlanAllocation(
        category: mockCategories.firstWhere((c) => c.id == 'dining'),
        amount: 12345,
        threshold: 90),
  ];

  // Mirrors lib/app/router.dart's /budget-plan route.
  GoRouter router() => GoRouter(
        initialLocation: '/budget-plan',
        routes: <RouteBase>[
          GoRoute(
            path: '/budget-plan',
            builder: (c, s) => BudgetPlanPage(
              initial: custom,
              reviewing: s.uri.queryParameters['step'] == 'review',
            ),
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
      ],
      child: MaterialApp.router(
          theme: buildDarkTheme(), routerConfig: r),
    ));
    await tester.pumpAndSettle();
    drainOverflow(tester);
    return r;
  }

  String loc(GoRouter r) =>
      r.routerDelegate.currentConfiguration.uri.toString();

  testWidgets('Continue puts step=review in the URL; history back returns',
      (tester) async {
    final r = await open(tester);
    expect(loc(r), '/budget-plan');
    await tester.tap(find.text('Continue to Review'));
    await tester.pumpAndSettle();
    expect(loc(r), '/budget-plan?step=review');
    expect(find.text('Save Plan'), findsOneWidget);
    // Simulate browser Back: the history entry becomes /budget-plan again.
    r.go('/budget-plan');
    await tester.pumpAndSettle();
    expect(find.text('Category allocations'), findsOneWidget);
    expect(find.text('Save Plan'), findsNothing);
    expect(find.textContaining('/ ₹12,345'), findsOneWidget);
    expect(find.text('Alert at 90%'), findsOneWidget);
  });

  testWidgets('footer Back to allocation updates the URL and keeps data',
      (tester) async {
    final r = await open(tester);
    await tester.tap(find.text('Continue to Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back to allocation'));
    await tester.pumpAndSettle();
    expect(loc(r), '/budget-plan');
    expect(find.textContaining('/ ₹12,345'), findsOneWidget);
  });

  testWidgets('reload on ?step=review restores Review; nav stays',
      (tester) async {
    await open(tester, '/budget-plan?step=review');
    expect(find.text('Save Plan'), findsOneWidget);
    expect(find.text('Back to allocation'), findsOneWidget);
    expect(find.byType(BmBottomNav), findsOneWidget);
  });
}
