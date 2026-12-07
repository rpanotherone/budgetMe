import 'package:spenticals/core/widgets/v2/bm_rows.dart';
import 'package:spenticals/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  group('Budget (v2)', () {
    testWidgets('allocated header, envelope rows, Reports button',
        (tester) async {
      final router = await pumpAppPage(
          tester, '/budget-plan', const BudgetPlanPage(),
          size: const Size(430, 1400));
      drainOverflow(tester);
      // 38,500 of 60,000 allocated = 64%.
      expect(find.text('64% allocated'), findsOneWidget);
      expect(find.byType(BmEnvelopeRow), findsNWidgets(4));
      expect(find.text('₹9,200 / ₹10,000'), findsOneWidget); // Dining
      await tester.tap(find.byTooltip('Reports'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/reports'), findsOneWidget);
      expect(router.canPop(), isTrue);
    });
  });

  group('Profile (v2)', () {
    testWidgets('header row, stats strip, Money and App sections, Sign Out',
        (tester) async {
      await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2400));
      drainOverflow(tester);
      // Avatar, name and Edit share one row.
      final name = tester.getTopLeft(find.text('Ada Lovelace'));
      final edit = tester.getTopLeft(find.text('Edit'));
      expect((name.dy - edit.dy).abs(), lessThan(40));
      expect(find.text('Free'), findsNothing);
      for (final t in <String>[
        'Entries',
        'Months on plan',
        'Saved',
        'MONEY',
        'APP',
        'Sync & backup',
        'Sign Out',
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(tester.getTopLeft(find.text('MONEY')).dy,
          lessThan(tester.getTopLeft(find.text('APP')).dy));
    });
  });
}
