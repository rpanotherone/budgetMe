import 'package:budgetme/core/widgets/v2/bm_rows.dart';
import 'package:budgetme/features/budgets/presentation/pages/budget_plan_page.dart';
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
}
