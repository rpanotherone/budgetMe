import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/core/online/profile_export.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/notifications/application/notifications_providers.dart';
import 'package:spenticals/features/rules/data/rules_repository.dart';
import 'package:spenticals/features/rules/presentation/pages/rules_page.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';

import '../../support/local_db.dart';
import '../../support/page_harness.dart';

void main() {
  test('rules are kept on the phone and travel with the upload', () async {
    final h = await LocalHarness.create();
    addTearDown(h.close);
    final repo = LocalRulesRepository(h.db);
    final dairy = h.sys('expense.groceries.milk_dairy');
    await repo.create(h.group, RuleDraft.keyword(' Amul ', dairy));
    await repo.create(h.group, const RuleDraft.large(500000));
    await expectLater(repo.create(h.group, RuleDraft.keyword(' ', dairy)), throwsA(isA<Object>()));
    await expectLater(repo.create(h.group, const RuleDraft.large(0)), throwsA(isA<Object>()));

    final rules = await repo.list(h.group);
    expect(rules.map((r) => r.keyword), <String?>['Amul', null]);
    expect(suggestCategoryId(rules, 'amul milk', CategoryType.expense), dairy);
    expect(suggestCategoryId(rules, 'amul milk', CategoryType.income), isNull);
    expect(largeSpendThreshold(rules), 500000);

    final sent = (await exportProfile(h.db))['rules']! as List<Object?>;
    expect(sent.length, 2);
    expect(((sent.first! as Map<String, Object?>)['rule']! as Map<String, Object?>)['categoryId'], dairy);

    await repo.delete(h.group, rules.first.id);
    expect((await repo.list(h.group)).single.kind, RuleKind.large);
  });

  test('a large expense raises a notice', () {
    final out = buildNotifications(
      groupId: 'g',
      summary: null,
      events: const [],
      readIds: const <String>{},
      now: DateTime(2026, 11, 15),
      largeSpends: <Transaction>[
        Transaction(
            id: 't1',
            groupId: 'g',
            type: CategoryType.expense,
            amountPaise: 900000,
            date: DateTime(2026, 11, 3),
            categoryId: 'c',
            categoryName: 'Travel',
            version: 0),
      ],
    );
    expect(out.single.title, contains('Large expense'));
    expect(out.single.body, contains('Travel'));
  });

  testWidgets('rules page lists the rules', (tester) async {
    await pumpAppPage(tester, '/rules', const RulesPage());
    expect(find.textContaining('swiggy → Dining'), findsOneWidget);
    expect(find.text('Large expense'), findsOneWidget);
  });

  testWidgets('Add expense picks the category a keyword rule names, and drops it with the word', (tester) async {
    await pumpAppPage(tester, '/add-expense', const AddExpensePage(), size: const Size(430, 2400));
    final note = find.byType(TextField).last;
    final selected = find.bySemanticsLabel(RegExp('Dining.*selected|selected.*Dining', caseSensitive: false));
    await tester.enterText(note, 'Swiggy dinner');
    await tester.pumpAndSettle();
    final handle = tester.ensureSemantics();
    await tester.pumpAndSettle();
    expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp('^Dining')).first),
        isSemantics(isSelected: true),
        reason: selected.toString());
    await tester.enterText(note, 'dinner');
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.bySemanticsLabel(RegExp('^Dining')).first), isSemantics(isSelected: false));
    handle.dispose();
  });
}
