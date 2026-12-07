import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/budgets/application/plans_providers.dart';
import 'package:spenticals/features/budgets/data/mock_plans_repository.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/categories/data/category_failure.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/categories/data/mock_categories_repository.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/transactions/data/expense_validation.dart';
import 'package:spenticals/features/transactions/data/mock_transactions_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/auth_fakes.dart';
import '../../support/categories_fakes.dart';
import '../../support/groups_fakes.dart';
import '../../support/page_harness.dart';
import '../../support/plans_fakes.dart';
import '../../support/transactions_fakes.dart';

final _now = DateTime(2026, 3, 15, 10, 30);

class _Env {
  _Env(this.router, this.container, this.cats, this.txns, this.plans);
  final GoRouter router;
  final ProviderContainer container;
  final MockCategoriesRepository cats;
  final MockTransactionsRepository txns;
  final MockPlansRepository plans;
}

/// Pumps HOME_STUB with the Add Expense page pushed on top, so back-stack behaviour is real. `/transactions` is a
/// stub so the post-save navigation can be asserted.
Future<_Env> _open(
  WidgetTester tester, {
  String? group,
  MockCategoriesRepository? cats,
}) async {
  tester.view.physicalSize = const Size(430, 1700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/home',
    routes: <RouteBase>[
      GoRoute(
        path: '/home',
        builder: (_, __) => const Scaffold(body: Text('HOME_STUB')),
      ),
      GoRoute(
        path: '/transactions',
        builder: (_, __) => const Scaffold(body: Text('ACTIVITY_STUB')),
      ),
      GoRoute(
        path: '/add-expense',
        builder: (_, __) => const AddExpensePage(),
      ),
    ],
  );
  final categories = cats ?? MockCategoriesRepository();
  final txns = MockTransactionsRepository(categories: categories)
    ..today = DateTime(2026, 3, 15);
  final plans = MockPlansRepository(seedMonth: const PlanMonth(2026, 3));
  final container = ProviderContainer(overrides: [
    authSessionControllerProvider.overrideWith(() => FakeSession()),
    secureStorageProvider.overrideWithValue(FakeSecureStorage()),
    clockProvider.overrideWithValue(() => _now),
    ...groupsOverrides(),
    ...categoriesOverrides(categories),
    ...plansOverrides(plans),
    ...transactionsOverrides(repo: txns),
    if (group != null)
      selectedGroupIdProvider.overrideWith(() => PickedGroup(group)),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(theme: buildDarkTheme(), routerConfig: router),
  ));
  await tester.pumpAndSettle();
  router.push('/add-expense');
  await tester.pumpAndSettle();
  return _Env(router, container, categories, txns, plans);
}

Finder get _amountField => find.byType(TextField).first;
Finder get _noteField => find.byType(TextField).last;

TextButton _saveButton(WidgetTester tester) =>
    tester.widget<TextButton>(find.ancestor(
      of: find.textContaining('Save '),
      matching: find.byType(TextButton),
    ));

Future<void> _pickCategory(WidgetTester tester, String name) async {
  await tester.tap(find.bySemanticsLabel(name).first);
  await tester.pumpAndSettle();
}

Future<TransactionPage> _all(_Env e, [String group = 'g-personal']) =>
    e.txns.list(group, TransactionFilters.none);

void main() {
  setUpAll(loadRoboto);

  group('validators', () {
    test('amount', () {
      expect(validateAmount(''), 'Enter an amount');
      expect(validateAmount('   '), 'Enter an amount');
      expect(validateAmount('0'), 'Amount must be greater than 0');
      expect(validateAmount('0.00'), 'Amount must be greater than 0');
      expect(validateAmount('-5'), 'Amount must be greater than 0');
      expect(validateAmount('abc'), 'Enter a valid amount');
      expect(validateAmount('1.2.3'), 'Enter a valid amount');
      expect(validateAmount('1.234'), 'Use at most 2 decimal places');
      expect(validateAmount('100000000'), 'Amount is too large');
      expect(validateAmount('99999999.99'), isNull);
      expect(validateAmount('680'), isNull);
      expect(validateAmount('1,250.5'), isNull);
      expect(validateAmount('.5'), isNull);
      expect(validateAmount('12.'), isNull);
    });
    test('note', () {
      expect(validateNote(null), isNull);
      expect(validateNote('a' * 200), isNull);
      expect(validateNote('a' * 201), 'Note must be at most 200 characters');
    });
  });

  testWidgets(
      'starts empty: real categories, date is today, no fake tags, Save enabled',
      (tester) async {
    await _open(tester);
    expect(_saveButton(tester).onPressed, isNotNull);
    expect(find.text('Enter an amount greater than ₹0.'), findsNothing);
    expect(find.text('Choose a category.'), findsNothing);
    expect(find.text('Today, 15 Mar 2026'), findsOneWidget);
    expect(find.text('March 2026'), findsOneWidget);
    expect(find.text('Saving to Personal'), findsOneWidget);
    // categories come from the Categories API (the mock repository), not the old hard-coded list
    expect(find.text('Housing & rent'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Dining out'), findsOneWidget);
    expect(find.text('Shopping'), findsNothing);
    expect(find.textContaining('Verified'), findsNothing);
    // the old mock plan picker and budget-impact line are gone
    expect(find.text('Budget plan'), findsNothing);
    expect(find.textContaining('will be at'), findsNothing);
  });

  testWidgets('Receipt and Recurring are visibly disabled Coming soon',
      (tester) async {
    final e = await _open(tester);
    expect(find.text('Coming soon'), findsNWidgets(2));
    final semantics = tester.ensureSemantics();
    for (final label in <String>[
      'Recurring, coming soon',
      'Add receipt (photo or PDF), coming soon',
    ]) {
      expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(hasEnabledState: true, isEnabled: false, isButton: true));
    }
    semantics.dispose();
    // tapping them does nothing: no frequency chips, no navigation, no snack bar
    await tester.tap(find.text('Recurring'));
    await tester.tap(find.text('Add receipt (photo or PDF)'));
    await tester.pumpAndSettle();
    expect(find.text('Daily'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Add expense'), findsOneWidget);
    expect((await _all(e)).items, isEmpty);
  });

  testWidgets('inline amount validation and numeric input filtering',
      (tester) async {
    await _open(tester);
    await tester.enterText(_amountField, 'abc');
    await tester.pump();
    expect(tester.widget<TextField>(_amountField).controller!.text, isEmpty);

    await tester.enterText(_amountField, '0');
    await tester.pump();
    expect(find.text('Enter an amount greater than ₹0.'), findsOneWidget);

    await tester.enterText(_amountField, '1.234');
    await tester.pump();
    expect(find.text('Use at most 2 decimal places'), findsOneWidget);

    await tester.enterText(_amountField, '680.50');
    await tester.pump();
    expect(find.text('Use at most 2 decimal places'), findsNothing);
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(find.text('Choose a category.'), findsOneWidget);

    final field = tester.widget<TextField>(_amountField);
    expect(field.keyboardType,
        const TextInputType.numberWithOptions(decimal: true));
    expect(field.decoration!.prefixText, '₹ ');
  });

  testWidgets('note longer than 200 chars is rejected, newlines are filtered',
      (tester) async {
    final e = await _open(tester);
    await tester.enterText(_amountField, '10');
    await _pickCategory(tester, 'Dining out');
    await tester.enterText(_noteField, 'a\nb');
    await tester.pump();
    expect(tester.widget<TextField>(_noteField).controller!.text, 'ab');
    await tester.enterText(_noteField, 'x' * 201);
    await tester.pump();
    expect(find.text('Note must be at most 200 characters'), findsOneWidget);
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(find.text('Expense saved'), findsNothing);
    expect((await _all(e)).items, isEmpty);
  });

  testWidgets('income/expense toggle swaps the real categories and titles',
      (tester) async {
    await _open(tester);
    await _pickCategory(tester, 'Dining out');
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Income'));
    await tester.pumpAndSettle();
    expect(find.text('Add income'), findsOneWidget);
    expect(find.text('Save Income'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNothing); // selection cleared
    expect(find.text('Salary'), findsOneWidget);
    expect(find.text('Business'), findsOneWidget);
    expect(find.text('Dining out'), findsNothing);
  });

  testWidgets('hidden and archived categories are not offered', (tester) async {
    final cats = MockCategoriesRepository();
    await cats.hide('g-personal', 'sys-groceries');
    final made = await cats.create('g-personal',
        name: 'Old stuff', type: CategoryType.expense);
    await cats.archive('g-personal', made.id);
    await _open(tester, cats: cats);
    expect(find.text('Groceries'), findsNothing);
    expect(find.text('Old stuff'), findsNothing);
    expect(find.text('Dining out'), findsOneWidget);
  });

  testWidgets(
      'save: POSTs type, exact paise, category, chosen date and description; success goes to Activity',
      (tester) async {
    final e = await _open(tester);
    await tester.enterText(_amountField, '1,250.50');
    await _pickCategory(tester, 'Groceries');
    await tester.enterText(_noteField, '  Weekly shop  ');
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    expect(find.text('ACTIVITY_STUB'), findsOneWidget);
    expect(find.text('Expense saved'), findsOneWidget);
    expect(e.txns.calls, contains('create:g-personal'));
    final rows = (await _all(e)).items;
    expect(rows, hasLength(1));
    expect(rows.single.type, CategoryType.expense);
    expect(rows.single.amountPaise, 125050);
    expect(rows.single.categoryId, 'sys-groceries');
    expect(rows.single.description, 'Weekly shop');
    expect(rows.single.date, DateTime(2026, 3, 15));
  });

  testWidgets('income save wires type INCOME', (tester) async {
    final e = await _open(tester);
    await tester.tap(find.bySemanticsLabel('Income'));
    await tester.pumpAndSettle();
    await tester.enterText(_amountField, '85000');
    await _pickCategory(tester, 'Salary');
    await tester.tap(find.text('Save Income'));
    await tester.pumpAndSettle();
    expect(find.text('Income saved'), findsOneWidget);
    final row = (await _all(e)).items.single;
    expect(row.type, CategoryType.income);
    expect(row.amountPaise, 8500000);
    expect(row.description, isNull);
  });

  testWidgets('a sub-category from More can be saved', (tester) async {
    final e = await _open(tester);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Restaurants'), findsOneWidget); // indented child row
    await tester.tap(find.text('Restaurants'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.enterText(_amountField, '99');
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();
    expect((await _all(e)).items.single.categoryId, 'sys-restaurants');
  });

  testWidgets(
      'after a save the plan summaries are invalidated (Budget reflects it)',
      (tester) async {
    final e = await _open(tester);
    const key = PlanKey('g-personal', PlanMonth(2026, 3));
    final sub = e.container.listen(currentPlanProvider(key), (_, __) {});
    addTearDown(sub.close);
    await e.container.read(currentPlanProvider(key).future);
    final before = e.plans.calls.where((c) => c.startsWith('current:')).length;
    await tester.enterText(_amountField, '5');
    await _pickCategory(tester, 'Dining out');
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();
    await e.container.read(currentPlanProvider(key).future);
    final after = e.plans.calls.where((c) => c.startsWith('current:')).length;
    expect(after, greaterThan(before));
  });

  group('failures keep the user on the form', () {
    Future<void> fill(WidgetTester tester) async {
      await tester.enterText(_amountField, '5');
      await _pickCategory(tester, 'Dining out');
      await tester.tap(find.text('Save Expense'));
      await tester.pumpAndSettle();
    }

    testWidgets('400 shows the server message and keeps the form',
        (tester) async {
      final e = await _open(tester);
      e.txns.failNext =
          const TransactionValidationFailure('amount must be more than 0');
      await fill(tester);
      expect(find.text('ACTIVITY_STUB'), findsNothing);
      expect(find.text('amount must be more than 0'), findsOneWidget);
      expect(_saveButton(tester).onPressed, isNotNull); // can retry
      await tester.tap(find.text('Save Expense'));
      await tester.pumpAndSettle();
      expect(find.text('ACTIVITY_STUB'), findsOneWidget); // retry works
    });

    testWidgets('409 archived category: dialog, selection cleared',
        (tester) async {
      final e = await _open(tester);
      e.txns.failNext =
          const TransactionConflictFailure('That category is archived');
      await fill(tester);
      expect(find.text('This cannot be done yet'), findsOneWidget);
      expect(find.text('That category is archived'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(find.text('Add expense'), findsOneWidget);
    });

    testWidgets('404 category: message shown, selection cleared',
        (tester) async {
      final e = await _open(tester);
      e.txns.failNext = const TransactionNotFoundFailure('Category not found');
      await fill(tester);
      expect(find.text('Category not found'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
    });

    testWidgets('403: Not allowed dialog with the role hint', (tester) async {
      final e = await _open(tester);
      e.txns.failNext = const TransactionForbiddenFailure(
          'You do not have permission to do this in this group');
      await fill(tester);
      expect(find.text('Not allowed'), findsOneWidget);
      expect(
          find.textContaining('Your role may have changed.'), findsOneWidget);
    });

    testWidgets('404 group: the user is told and the selection resets',
        (tester) async {
      final e = await _open(tester);
      e.txns.failNext = const TransactionNotFoundFailure('Group not found');
      await fill(tester);
      expect(find.text('That group is no longer available to you.'),
          findsOneWidget);
    });

    testWidgets('network error shows a snack bar', (tester) async {
      final e = await _open(tester);
      e.txns.failNext = const TransactionUnavailableFailure(
          'Could not connect to the server.');
      await fill(tester);
      expect(find.text('Could not connect to the server.'), findsOneWidget);
      expect(find.text('Add expense'), findsOneWidget);
    });
  });

  testWidgets('date picker changes the date that is sent', (tester) async {
    final e = await _open(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^Date:')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('10 Mar 2026'), findsOneWidget);
    await tester.enterText(_amountField, '5');
    await _pickCategory(tester, 'Dining out');
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();
    expect((await _all(e)).items.single.date, DateTime(2026, 3, 10));
  });

  testWidgets('a VIEWER cannot add: read-only state, no Save', (tester) async {
    final e = await _open(tester, group: 'g-flat');
    expect(find.text('View only'), findsOneWidget);
    expect(find.textContaining('Viewer'), findsWidgets);
    expect(find.text('Save Expense'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(e.txns.calls.where((c) => c.startsWith('create')), isEmpty);
  });

  testWidgets('category load error shows Retry and recovers', (tester) async {
    final cats = MockCategoriesRepository();
    await _open(tester, cats: cats);
    cats.failure = const CategoryUnavailableFailure('Categories are down');
    await tester.tap(find.bySemanticsLabel('Income'));
    await tester.pumpAndSettle();
    expect(find.text('Categories are down'), findsOneWidget);
    cats.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Salary'), findsOneWidget);
  });

  group('UX-THEME-9 states', () {
    testWidgets('Save on an empty form shows both messages, with icons',
        (tester) async {
      final e = await _open(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(find.text('Enter an amount greater than ₹0.'), findsOneWidget);
      expect(find.text('Choose a category.'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsNWidgets(2));
      expect(e.txns.calls.where((c) => c.startsWith('create')), isEmpty);
      expect(find.text('Description (optional)'), findsOneWidget);
    });

    testWidgets('amount, then category, clear their messages', (tester) async {
      await _open(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      await tester.enterText(_amountField, '5');
      await tester.pump();
      expect(find.text('Enter an amount greater than ₹0.'), findsNothing);
      await _pickCategory(tester, 'Dining out');
      expect(find.text('Choose a category.'), findsNothing);
    });

    testWidgets('header: Close top-left, month pill', (tester) async {
      await _open(tester);
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.text('March 2026'), findsOneWidget);
      expect(find.text('Add expense'), findsOneWidget);
    });
  });

  group('unsaved-changes confirmation', () {
    testWidgets('pristine form closes without asking', (tester) async {
      await _open(tester);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.text('HOME_STUB'), findsOneWidget);
    });

    testWidgets('close button: keep editing, then discard', (tester) async {
      await _open(tester);
      await tester.enterText(_amountField, '12');
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);

      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.text('Add expense'), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('HOME_STUB'), findsOneWidget);
    });

    testWidgets('system back is intercepted too', (tester) async {
      await _open(tester);
      await tester.tap(find.bySemanticsLabel('Income'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      expect(find.text('HOME_STUB'), findsNothing);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('HOME_STUB'), findsOneWidget);
    });

    testWidgets('saved form does not ask when leaving', (tester) async {
      await _open(tester);
      await tester.enterText(_amountField, '5');
      await _pickCategory(tester, 'Dining out');
      await tester.tap(find.text('Save Expense'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.text('ACTIVITY_STUB'), findsOneWidget);
    });
  });
}
