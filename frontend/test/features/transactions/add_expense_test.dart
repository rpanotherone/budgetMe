import 'package:budgetme/core/theme/app_theme.dart';
import 'package:budgetme/core/security/secure_storage_provider.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/features/auth/application/auth_session_controller.dart';
import 'package:budgetme/features/categories/data/mock_categories.dart';
import 'package:budgetme/features/transactions/data/expense_draft_sink.dart';
import 'package:budgetme/features/transactions/data/expense_validation.dart';
import 'package:budgetme/features/transactions/data/money_entry.dart';
import 'package:budgetme/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/auth_fakes.dart';
import '../../support/page_harness.dart';

class _CapturingSink implements ExpenseDraftSink {
  final List<ExpenseDraft> drafts = <ExpenseDraft>[];
  Object? failWith;

  @override
  Future<void> submit(ExpenseDraft draft) async {
    if (failWith != null) throw failWith!;
    drafts.add(draft);
  }
}

final _now = DateTime(2026, 3, 15, 10, 30);

/// Pumps HOME_STUB with the Add Expense page pushed on top, so back-stack behaviour is real.
Future<(GoRouter, ProviderContainer)> _open(
  WidgetTester tester, {
  _CapturingSink? sink,
  ReceiptPlaceholder? receipt,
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
        path: '/add-expense',
        builder: (_, __) => AddExpensePage(initialReceipt: receipt),
      ),
      GoRoute(
        path: '/receipt',
        builder: (_, __) => const Scaffold(body: Text('RECEIPT_STUB')),
      ),
    ],
  );
  final container = ProviderContainer(overrides: [
    authSessionControllerProvider.overrideWith(() => FakeSession()),
    secureStorageProvider.overrideWithValue(FakeSecureStorage()),
    clockProvider.overrideWithValue(() => _now),
    if (sink != null) expenseDraftSinkProvider.overrideWithValue(sink),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(theme: buildDarkTheme(), routerConfig: router),
  ));
  await tester.pumpAndSettle();
  router.push('/add-expense');
  await tester.pumpAndSettle();
  return (router, container);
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

  testWidgets('starts empty: Save enabled, no errors yet, date is today',
      (tester) async {
    await _open(tester);
    expect(_saveButton(tester).onPressed, isNotNull);
    expect(find.text('Enter an amount greater than ₹0.'), findsNothing);
    expect(find.text('Choose a category.'), findsNothing);
    expect(find.text('Today, 15 Mar 2026'), findsOneWidget);
    expect(find.text('March 2026'),
        findsOneWidget); // header subtitle follows the clock
    expect(find.textContaining('28 May'), findsNothing);
  });

  testWidgets('inline amount validation and numeric input filtering',
      (tester) async {
    await _open(tester);
    await tester.enterText(_amountField, 'abc');
    await tester.pump();
    expect(find.text('abc'), findsNothing); // letters are filtered out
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
    // amount ok but no category yet
    expect(find.text('Choose a category.'), findsNothing); // shown on Save
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(find.text('Choose a category.'), findsOneWidget);

    final field = tester.widget<TextField>(_amountField);
    expect(field.keyboardType,
        const TextInputType.numberWithOptions(decimal: true));
    expect(field.decoration!.prefixText, '₹ ');
  });

  testWidgets('note longer than 200 chars is rejected', (tester) async {
    await _open(tester);
    await tester.enterText(_amountField, '10');
    await _pickCategory(tester, 'Dining');
    expect(_saveButton(tester).onPressed, isNotNull);
    await tester.enterText(_noteField, 'x' * 201);
    await tester.pump();
    expect(find.text('Note must be at most 200 characters'), findsOneWidget);
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(find.text('Expense saved'), findsNothing);
  });

  testWidgets('income/expense toggle swaps categories, labels and title',
      (tester) async {
    await _open(tester);
    await _pickCategory(tester, 'Dining');
    // selected tile shows a check badge and is exposed as selected
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Income'));
    await tester.pumpAndSettle();
    expect(find.text('Add income'), findsOneWidget);
    expect(find.text('Save Income'), findsOneWidget);
    // the expense category was cleared because it does not apply to income: no tile is selected
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(find.text('Salary'), findsOneWidget);
    expect(find.text('Freelance'), findsOneWidget);
    expect(find.text('Dining'), findsNothing);
  });

  testWidgets('save: hands the draft to the sink, shows success, pops',
      (tester) async {
    final sink = _CapturingSink();
    await _open(tester, sink: sink);
    await tester.enterText(_amountField, '1,250.50');
    await _pickCategory(tester, 'Groceries');
    await tester.enterText(_noteField, '  Weekly shop  ');
    await tester.tap(find.text('Recurring'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekly'));
    await tester.pumpAndSettle();
    expect(_saveButton(tester).onPressed, isNotNull);

    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    expect(find.text('HOME_STUB'), findsOneWidget); // popped
    expect(find.text('Expense saved'), findsOneWidget); // SnackBar
    expect(sink.drafts, hasLength(1));
    final d = sink.drafts.single;
    expect(d.type, MoneyEntryType.expense);
    expect(d.amount, 1250.5);
    expect(d.category.id, 'groceries');
    expect(d.note, 'Weekly shop');
    expect(d.recurring, isTrue);
    expect(d.frequency, RecurrenceFrequency.weekly);
    expect(d.date, DateTime(2026, 3, 15));
    expect(d.plan.id, 'monthly');
  });

  testWidgets('income save wires type INCOME and the in-memory sink',
      (tester) async {
    final (_, container) = await _open(tester);
    await tester.tap(find.bySemanticsLabel('Income'));
    await tester.pumpAndSettle();
    await tester.enterText(_amountField, '85000');
    await _pickCategory(tester, 'Salary');
    await tester.tap(find.text('Save Income'));
    await tester.pumpAndSettle();
    expect(find.text('Income saved'), findsOneWidget);
    final saved = container.read(savedEntriesProvider);
    expect(saved, hasLength(1));
    expect(saved.single.type, MoneyEntryType.income);
    expect(saved.single.type.wire, 'INCOME');
    expect(saved.single.signedAmount, 85000);
  });

  testWidgets('a failing sink keeps the user on the form with an error',
      (tester) async {
    final sink = _CapturingSink()..failWith = Exception('boom');
    await _open(tester, sink: sink);
    await tester.enterText(_amountField, '5');
    await _pickCategory(tester, 'Dining');
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();
    expect(find.text('HOME_STUB'), findsNothing);
    expect(find.text('Add expense'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(_saveButton(tester).onPressed, isNotNull); // can retry
  });

  testWidgets('date picker changes the date', (tester) async {
    final sink = _CapturingSink();
    await _open(tester, sink: sink);
    await tester.tap(find.bySemanticsLabel(RegExp('^Date:')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('10 Mar 2026'), findsOneWidget);
    await tester.enterText(_amountField, '5');
    await _pickCategory(tester, 'Dining');
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();
    expect(sink.drafts.single.date, DateTime(2026, 3, 10));
  });

  testWidgets('v2: Add receipt opens the Receipt screen', (tester) async {
    await _open(tester);
    await tester.tap(find.bySemanticsLabel('Add receipt (photo or PDF)'));
    await tester.pumpAndSettle();
    expect(find.text('RECEIPT_STUB'), findsOneWidget);
  });

  group('UX-THEME-9 states', () {
    testWidgets('Save on an empty form shows both messages, with icons',
        (tester) async {
      final sink = _CapturingSink();
      await _open(tester, sink: sink);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(find.text('Enter an amount greater than ₹0.'), findsOneWidget);
      expect(find.text('Choose a category.'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsNWidgets(2));
      expect(find.text('Tap to edit'), findsNothing);
      expect(sink.drafts, isEmpty);
      // Description is optional and never errors.
      expect(find.text('Description (optional)'), findsOneWidget);
    });

    testWidgets('amount, then category, clear their messages', (tester) async {
      await _open(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      await tester.enterText(_amountField, '5');
      await tester.pump();
      expect(find.text('Enter an amount greater than ₹0.'), findsNothing);
      await _pickCategory(tester, 'Dining');
      expect(find.text('Choose a category.'), findsNothing);
    });

    testWidgets('category tiles (v2): 7 + More in a 4-column grid, radio group',
        (tester) async {
      await _open(tester);
      expect(find.text('More'), findsOneWidget);
      expect(find.text('Shopping'), findsOneWidget); // v2: up to 7 tiles shown
      await _pickCategory(tester, 'Dining');
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Shopping'), findsNWidgets(2)); // grid + picker sheet
      await tester.tap(find.text('Shopping').last);
      await tester.pumpAndSettle();
      // the picked category is surfaced in the grid
      expect(find.text('Shopping'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('recurring shows frequency chips and Ends', (tester) async {
      await _open(tester);
      expect(find.text('Daily'), findsNothing);
      await tester.tap(find.text('Recurring'));
      await tester.pumpAndSettle();
      for (final l in <String>['Daily', 'Weekly', 'Monthly', 'Yearly']) {
        expect(find.text(l), findsOneWidget);
      }
      expect(find.text('Ends'), findsOneWidget);
      expect(find.text('Never'), findsOneWidget);
    });

    testWidgets('receipt drop area text and attached row', (tester) async {
      await _open(tester,
          receipt: const ReceiptPlaceholder('receipt_pizza_palace.jpg', 1258291));
      expect(find.text('receipt_pizza_palace.jpg'), findsOneWidget);
      expect(find.text('1.2 MB'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove receipt'));
      await tester.pumpAndSettle();
      expect(find.text('Add receipt (photo or PDF)'), findsOneWidget);
      expect(
          find.text(
              'Placeholder: capture and upload arrive with the receipts module'),
          findsOneWidget);
    });

    testWidgets('receipt over 10 MB shows the error', (tester) async {
      await _open(tester,
          receipt: const ReceiptPlaceholder('big.pdf', 11 * 1024 * 1024));
      expect(
          find.text('That file is larger than 10 MB. Choose a smaller photo or PDF.'),
          findsOneWidget);
      expect(find.text('Add receipt (photo or PDF)'), findsOneWidget);
    });

    testWidgets('header: Close top-left, month pill, no bottom nav',
        (tester) async {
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
      await _open(tester, sink: _CapturingSink());
      await tester.enterText(_amountField, '5');
      await _pickCategory(tester, 'Dining');
      await tester.tap(find.text('Save Expense'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.text('HOME_STUB'), findsOneWidget);
    });
  });

  testWidgets('v2 layout: Expense first, amount caption, inline budget impact',
      (tester) async {
    await _open(tester);
    expect(find.text('Add expense'), findsOneWidget);
    expect(find.text('Amount in rupees'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Expense')).dx,
        lessThan(tester.getTopLeft(find.text('Income')).dx));
    await tester.enterText(_amountField, '500');
    await _pickCategory(tester, 'Dining');
    expect(find.textContaining('Dining will be at'), findsOneWidget);
    expect(find.textContaining('after this'), findsOneWidget);
  });
}
