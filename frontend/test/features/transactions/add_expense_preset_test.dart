import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

/// Home's quick actions open Add expense with `?type=expense` or `?type=income`; the page takes it as `initialType`.
final _now = DateTime(2026, 3, 15, 10, 30);

Future<void> _pump(WidgetTester tester, AddExpensePage page) async {
  await pumpAppPage(tester, '/add-expense', page,
      size: const Size(430, 1700),
      overrides: <Override>[clockProvider.overrideWithValue(() => _now)]);
  drainOverflow(tester);
}

void main() {
  setUpAll(loadRoboto);

  testWidgets('default is Expense', (tester) async {
    await _pump(tester, const AddExpensePage());
    expect(find.text('Save Expense'), findsOneWidget);
    expect(find.text('Dining out'), findsWidgets);
  });

  testWidgets('initialType income opens the Income form with income categories',
      (tester) async {
    await _pump(tester, const AddExpensePage(initialType: CategoryType.income));
    expect(find.text('Save Income'), findsOneWidget);
    expect(find.text('Save Expense'), findsNothing);
    expect(find.text('Salary'), findsWidgets);
    expect(find.text('Dining out'), findsNothing);
  });

  testWidgets('the preset alone is not an unsaved change', (tester) async {
    await _pump(tester, const AddExpensePage(initialType: CategoryType.income));
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
  });

  testWidgets('switching away from the preset is an unsaved change',
      (tester) async {
    await _pump(tester, const AddExpensePage(initialType: CategoryType.income));
    await tester.tap(find.bySemanticsLabel('Expense'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
  });
}
