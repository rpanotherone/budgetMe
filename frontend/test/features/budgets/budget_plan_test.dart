import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:budgetme/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:budgetme/features/categories/data/mock_categories.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

MockCategory _c(String id) => mockCategories.firstWhere((c) => c.id == id);

Future<void> _open(
  WidgetTester tester, {
  List<PlanAllocation>? initial,
  bool review = false,
  double textScale = 1.0,
  Size size = const Size(430, 2200),
}) async {
  await pumpAppPage(
    tester,
    '/budget-plan',
    BudgetPlanPage(initial: initial, reviewing: review),
    size: size,
    textScale: textScale,
    overrides: [
      clockProvider.overrideWithValue(() => DateTime(2026, 10, 13, 9)),
    ],
  );
  drainOverflow(tester);
}

TextButton _continue(WidgetTester tester) => tester.widget<TextButton>(find
    .ancestor(
        of: find.text('Continue to Review'), matching: find.byType(TextButton))
    .first);

void main() {
  setUpAll(loadRoboto);

  test('thresholds are 75 / 80 / 90 with default 80', () {
    expect(budgetAlertThresholds, <int>[75, 80, 90]);
    expect(defaultAlertThreshold, 80);
  });

  testWidgets('default: unallocated 21,500 in amberText, rows with alert text',
      (tester) async {
    await _open(tester);
    expect(find.text('October 2026 | Monthly Budget'), findsOneWidget);
    expect(find.text('Total envelope: ₹60,000'), findsOneWidget);
    expect(find.text('Unallocated'), findsOneWidget);
    expect(find.text('₹21,500'), findsOneWidget);
    expect(find.text('Alert at 75%'), findsOneWidget); // Transport
    expect(find.text('Alert at 90%'), findsOneWidget); // Utilities
    expect(find.text('Alert at 80%'), findsNWidgets(2));
    expect(_continue(tester).onPressed, isNotNull);
  });

  testWidgets('over-allocated: label, red amount, banner, Continue locked',
      (tester) async {
    await _open(tester, initial: <PlanAllocation>[
      PlanAllocation(category: _c('dining'), amount: 10000),
      PlanAllocation(category: _c('groceries'), amount: 10000),
      PlanAllocation(category: _c('transport'), amount: 8500, threshold: 75),
      PlanAllocation(category: _c('utilities'), amount: 33500, threshold: 90),
    ]);
    expect(find.text('Over-allocated by ₹2,000'), findsOneWidget);
    expect(find.text('−₹2,000'), findsOneWidget);
    expect(
        find.text(
            'Allocations exceed the total envelope by ₹2,000. Reduce a category to continue.'),
        findsOneWidget);
    expect(_continue(tester).onPressed, isNull);
  });

  testWidgets('fully allocated: success label and ₹0', (tester) async {
    await _open(tester, initial: <PlanAllocation>[
      PlanAllocation(category: _c('dining'), amount: 30000),
      PlanAllocation(category: _c('groceries'), amount: 30000),
    ]);
    expect(find.text('Everything is allocated'), findsOneWidget);
    expect(find.text('₹0'), findsOneWidget);
    expect(_continue(tester).onPressed, isNotNull);
  });

  testWidgets('empty: no categories yet, Add category, Continue not offered',
      (tester) async {
    await _open(tester, initial: const <PlanAllocation>[]);
    expect(find.text('No categories yet'), findsOneWidget);
    expect(find.text('Add categories to split your ₹60,000 envelope.'),
        findsOneWidget);
    expect(_continue(tester).onPressed, isNull);
  });

  group('allocation editor', () {
    testWidgets(
        'edit amount and threshold, Save updates the row and unallocated',
        (tester) async {
      await _open(tester);
      await tester
          .tap(find.bySemanticsLabel(RegExp('^Edit Dining allocation')));
      await tester.pumpAndSettle();
      expect(find.text('Dining allocation'), findsOneWidget);
      expect(find.text('Alert at'), findsOneWidget);
      for (final t in <String>['75%', '80%', '90%']) {
        expect(find.text(t), findsWidgets);
      }
      await tester.enterText(find.byType(TextField), '12500');
      await tester.tap(find.bySemanticsLabel('90%'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.textContaining('/ ₹12,500'), findsOneWidget);
      expect(find.text('₹19,000'),
          findsOneWidget); // 60,000 - 41,000 (21,500 - 2,500)
      expect(find.text('Alert at 90%'), findsNWidgets(2)); // Dining + Utilities
    });

    testWidgets('invalid amount is rejected inline and the sheet stays open',
        (tester) async {
      await _open(tester);
      await tester
          .tap(find.bySemanticsLabel(RegExp('^Edit Dining allocation')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '0');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Amount must be greater than 0'), findsOneWidget);
      expect(find.text('Dining allocation'), findsOneWidget);
    });

    testWidgets('add category picks an unused category then opens the editor',
        (tester) async {
      await _open(tester);
      await tester.tap(find.bySemanticsLabel('Add category').first);
      await tester.pumpAndSettle();
      expect(find.text('Shopping'), findsOneWidget); // not yet in the plan
      expect(
          find.descendant(
              of: find.byType(BottomSheet), matching: find.text('Dining')),
          findsNothing);
      await tester.tap(find.text('Shopping'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '5000');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.textContaining('/ ₹5,000'), findsOneWidget);
      expect(find.text('₹16,500'), findsOneWidget);
    });
  });

  group('Review step', () {
    testWidgets('bars, statuses and the threshold note', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, review: true);
      expect(find.text('Review'), findsWidgets);
      expect(find.text('92% used | alert at 80% reached'),
          findsOneWidget); // Dining 9,200 / 10,000
      expect(find.text('65% used'), findsOneWidget); // Groceries
      expect(
          find.text('Over by ₹400'), findsOneWidget); // Transport 8,900 / 8,500
      expect(find.text('40% used'), findsOneWidget); // Utilities
      expect(
          find.text('The vertical tick on each bar marks the alert threshold.'),
          findsOneWidget);
      expect(
          find.bySemanticsLabel(
              'Transport budget used, 105 percent, over budget'),
          findsOneWidget);
      expect(find.text('Save Plan'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('Continue goes to Review and Back to allocation returns',
        (tester) async {
      await _open(tester);
      await tester.tap(find.text('Continue to Review'));
      await tester.pumpAndSettle();
      expect(find.text('Save Plan'), findsOneWidget);
      await tester.tap(find.text('Back to allocation'));
      await tester.pumpAndSettle();
      expect(find.text('Category allocations'), findsOneWidget);
    });

    testWidgets('Save Plan is an explicit coming-soon', (tester) async {
      await _open(tester, review: true);
      await tester.tap(find.text('Save Plan'));
      await tester.pump();
      expect(find.text('Save Plan is coming soon'), findsOneWidget);
    });
  });

  testWidgets('1.5x text: pills move under the name, no overflow',
      (tester) async {
    await _open(tester, textScale: 1.5, size: const Size(360, 740));
    expect(tester.takeException(), isNull);
    await _open(tester,
        textScale: 2.0, size: const Size(360, 740), review: true);
    expect(tester.takeException(), isNull);
  });

  group('Plans tab navigation (CTO decision A)', () {
    final custom = <PlanAllocation>[
      PlanAllocation(category: _c('dining'), amount: 12345),
      PlanAllocation(category: _c('groceries'), amount: 5000, threshold: 90),
    ];

    testWidgets('bottom nav on Allocate and Review; no top-row Back',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester);
      expect(find.byType(BmBottomNav), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      expect(find.text('Back to allocation'), findsNothing); // hidden on step 1
      await tester.tap(find.text('Continue to Review'));
      await tester.pumpAndSettle();
      expect(find.byType(BmBottomNav), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      expect(find.text('Back to allocation'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('footer Back and the step indicator keep allocations',
        (tester) async {
      await _open(tester, initial: custom);
      await tester.tap(find.text('Continue to Review'));
      await tester.pumpAndSettle();
      expect(find.textContaining('₹12,345'), findsWidgets);
      await tester.tap(find.text('Back to allocation'));
      await tester.pumpAndSettle();
      expect(find.text('Category allocations'), findsOneWidget);
      expect(find.textContaining('/ ₹12,345'), findsOneWidget);
      expect(find.text('Alert at 90%'), findsOneWidget);
      await tester.tap(find.text('Continue to Review'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Step 2, Allocate'));
      await tester.pumpAndSettle();
      expect(find.text('Category allocations'), findsOneWidget);
      expect(find.textContaining('/ ₹12,345'), findsOneWidget);
    });

    testWidgets('system back on Review returns to Allocate', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, initial: custom, review: true);
      expect(find.text('Save Plan'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Category allocations'), findsOneWidget);
      expect(find.textContaining('/ ₹12,345'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('1.3x and 1.5x: Continue stays above the nav', (tester) async {
      for (final scale in <double>[1.3, 1.5]) {
        await _open(tester,
            textScale: scale, size: const Size(390, 700), initial: custom);
        await tester.ensureVisible(find.text('Continue to Review'));
        await tester.pump();
        final cont = tester.getRect(find.text('Continue to Review'));
        final nav = tester.getRect(find.byType(BmBottomNav));
        expect(cont.bottom, lessThanOrEqualTo(nav.top));
        expect(tester.takeException(), isNull);
      }
    });
  });
}
