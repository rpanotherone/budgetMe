import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import '../../support/categories_fakes.dart';
import '../../support/groups_fakes.dart';
import '../../support/home_fakes.dart';
import '../../support/plans_fakes.dart';
import '../../support/transactions_fakes.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

GoRouter _router(String initial, Widget page) => GoRouter(
      initialLocation: initial,
      routes: <RouteBase>[
        GoRoute(path: initial, builder: (_, __) => page),
        GoRoute(
          path: '/profile',
          builder: (_, __) => const Scaffold(body: Text('PROFILE_ROUTE')),
        ),
        GoRoute(
          path: '/add-expense',
          builder: (_, __) => const Scaffold(body: Text('ADD_EXPENSE_ROUTE')),
        ),
      ],
    );

void main() {
  _fabA11yAndClearanceTests();
  for (final entry in <String, Widget>{
    '/home': const HomePage(),
    '/transactions': const TransactionsPage(),
  }.entries) {
    for (final width in <double>[360, 430, 600]) {
      testWidgets(
          '${entry.key} @${width.toInt()}px: FAB does not cover Profile',
          (tester) async {
        tester.view.physicalSize = Size(width, 932);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final router = _router(entry.key, entry.value);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authSessionControllerProvider.overrideWith(() => _NoSession()),
              ...groupsOverrides(),
              ...categoriesOverrides(),
              ...transactionsOverrides(),
              ...plansOverrides(),
              ...homeOverrides(),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        // The test font (Ahem) is wider than the real one, so some headers overflow by a few px; that is
        // unrelated to this test.
        while (tester.takeException() != null) {}

        final fab = tester.getRect(find.byType(FloatingActionButton));
        final profile = tester.getRect(find.text('Profile'));
        expect(fab.overlaps(profile), isFalse,
            reason: 'FAB $fab must not overlap the Profile nav item $profile');

        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.text('PROFILE_ROUTE'), findsOneWidget);
        expect(find.text('ADD_EXPENSE_ROUTE'), findsNothing);
      });
    }
  }
}

class _NoSession extends AuthSessionController {
  @override
  Future<UserProfile?> build() async => null;
}

void _fabA11yAndClearanceTests() {
  for (final entry in <String, Widget>{
    '/home': const HomePage(),
    '/transactions': const TransactionsPage(),
  }.entries) {
    testWidgets('${entry.key}: FAB has an accessible name', (tester) async {
      final handle = tester.ensureSemantics();
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionControllerProvider.overrideWith(() => _NoSession()),
            ...groupsOverrides(),
            ...categoriesOverrides(),
            ...transactionsOverrides(),
            ...plansOverrides(),
            ...homeOverrides(),
          ],
          child: MaterialApp.router(
            routerConfig: _router(entry.key, entry.value),
          ),
        ),
      );
      await tester.pumpAndSettle();
      while (tester.takeException() != null) {}
      expect(find.bySemanticsLabel('Add expense'), findsOneWidget);
      // exactly ONE node in the semantics tree carries the name (nested duplicates break role-based lookups)
      var named = 0;
      void walk(SemanticsNode n) {
        if (n.label.contains('Add expense') ||
            n.tooltip.contains('Add expense')) {
          named++;
        }
        n.visitChildren((c) {
          walk(c);
          return true;
        });
      }

      // ignore: deprecated_member_use
      walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
      expect(named, 1, reason: 'one semantics node named Add expense');
      final node = tester.getSemantics(find.bySemanticsLabel('Add expense'));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('${entry.key} @360px: last row clears the FAB when scrolled',
        (tester) async {
      tester.view.physicalSize = const Size(360, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionControllerProvider.overrideWith(() => _NoSession()),
            ...groupsOverrides(),
            ...categoriesOverrides(),
            ...transactionsOverrides(),
            ...plansOverrides(),
            ...homeOverrides(),
          ],
          child: MaterialApp.router(
            routerConfig: _router(entry.key, entry.value),
          ),
        ),
      );
      await tester.pumpAndSettle();
      while (tester.takeException() != null) {}
      final scrollable = find.byType(Scrollable).first;
      await tester.drag(scrollable, const Offset(0, -5000));
      await tester.pumpAndSettle();
      while (tester.takeException() != null) {}

      final fab = tester.getRect(find.byType(FloatingActionButton));
      final amount = tester.getRect(find.text('−₹680').last);
      expect(fab.overlaps(amount), isFalse,
          reason: 'FAB $fab must not cover the last amount $amount');
    });
  }
}
