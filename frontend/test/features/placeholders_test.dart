import 'package:budgetme/core/security/secure_storage_provider.dart';
import 'package:budgetme/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:budgetme/features/categories/presentation/pages/categories_page.dart';
import 'package:budgetme/features/exports/presentation/pages/export_page.dart';
import 'package:budgetme/features/groups/presentation/pages/groups_page.dart';
import 'package:budgetme/features/icons/presentation/pages/icon_manager_page.dart';
import 'package:budgetme/features/investments/presentation/pages/investments_page.dart';
import 'package:budgetme/features/loans/presentation/pages/loans_page.dart';
import 'package:budgetme/features/notifications/presentation/pages/notifications_page.dart';
import 'package:budgetme/features/reports/presentation/pages/reports_page.dart';
import 'package:budgetme/features/sync/presentation/pages/sync_status_page.dart';
import 'package:budgetme/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_fakes.dart';
import '../support/page_harness.dart';

/// A2: no tappable is a silent no-op. Each placeholder control reacts visibly.
void main() {
  setUpAll(loadRoboto);

  Future<void> expectSoon(
    WidgetTester tester,
    Finder control,
    String feature,
  ) async {
    await tester.ensureVisible(control.first);
    await tester.tap(control.first);
    await tester.pump();
    expect(find.text('$feature is coming soon'), findsOneWidget,
        reason: feature);
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
        .clearSnackBars();
    await tester.pump();
  }

  testWidgets('Categories', (tester) async {
    await pumpAppPage(tester, '/categories', const CategoriesPage(),
        size: const Size(430, 2400));
    // Seeded list: expense groups and an income row with an amount pill.
    expect(find.text('Salary'), findsWidgets);
    expect(find.text('₹85,000'), findsOneWidget);

    // Income filter shows only income; Custom filter shows the empty state.
    await tester.tap(find.text('Income').first);
    await tester.pump();
    expect(find.text('Transport'), findsNothing);
    expect(find.text('₹85,000'), findsOneWidget);
    await tester.tap(find.text('Custom').first);
    await tester.pump();
    expect(find.text('No custom categories'), findsOneWidget);

    // Header Add icon opens the form; an empty save shows the validation error.
    await tester.tap(find.byTooltip('Add category'));
    await tester.pump();
    await tester.tap(find.text('Save Category'));
    await tester.pump();
    expect(find.text('Enter a category name.'), findsOneWidget);

    // A valid name saves, closes the form and lands on the Custom filter.
    await tester.enterText(find.byType(EditableText).first, 'Pets');
    await tester.pump();
    await tester.tap(find.text('Save Category'));
    await tester.pump();
    expect(find.text('Save Category'), findsNothing);
    expect(find.text('Pets'), findsWidgets);
    expect(find.text('No custom categories'), findsNothing);
  });

  testWidgets('Groups', (tester) async {
    await pumpAppPage(tester, '/groups', const GroupsPage(),
        size: const Size(430, 2400));
    await expectSoon(tester, find.byTooltip('Create group'), 'Create group');
    await expectSoon(tester, find.bySemanticsLabel('Open Singh Family'),
        'Open Singh Family');
    await expectSoon(
        tester, find.bySemanticsLabel('Invite member'), 'Invite member');
    await expectSoon(
        tester, find.bySemanticsLabel('Send reminders'), 'Send reminders');
  });

  testWidgets('Investments and Loans', (tester) async {
    await pumpAppPage(tester, '/investments', const InvestmentsPage(),
        size: const Size(430, 2400));
    await expectSoon(
        tester, find.byTooltip('Add investment'), 'Add investment');
    await expectSoon(
        tester, find.bySemanticsLabel('Holding details'), 'Holding details');
    await pumpAppPage(tester, '/loans', const LoansPage(),
        size: const Size(430, 2400));
    await expectSoon(tester, find.byTooltip('Add loan'), 'Add loan');
    await expectSoon(
        tester, find.bySemanticsLabel('Loan details'), 'Loan details');
    await expectSoon(
        tester, find.bySemanticsLabel('Record Repayment'), 'Record Repayment');
  });

  testWidgets('Reports and Export', (tester) async {
    final router = await pumpAppPage(tester, '/reports', const ReportsPage(),
        size: const Size(430, 2400));
    await expectSoon(tester, find.bySemanticsLabel('Custom range report'),
        'Custom range report');
    await tester.tap(find.byTooltip('Export report'));
    await tester.pumpAndSettle();
    expect(find.text('ROUTE:/export'), findsOneWidget);
    expect(router.canPop(), isTrue);

    await pumpAppPage(tester, '/export', const ExportPage(),
        size: const Size(430, 2400));
    await expectSoon(tester, find.bySemanticsLabel('PDF Report format'),
        'PDF Report format');
    await expectSoon(
        tester, find.bySemanticsLabel('Share via Email'), 'Share via Email');
    await expectSoon(
        tester, find.bySemanticsLabel('Generate Export'), 'Generate Export');
  });

  testWidgets('Export include switches are real local state', (tester) async {
    await pumpAppPage(tester, '/export', const ExportPage(),
        size: const Size(430, 2400));
    final sw = find.byType(Switch).at(2); // "Investment portfolio" starts off
    expect(tester.widget<Switch>(sw).value, isFalse);
    await tester.tap(sw);
    await tester.pump();
    expect(tester.widget<Switch>(find.byType(Switch).at(2)).value, isTrue);
  });

  testWidgets('Icon manager: icon and colour selection is real',
      (tester) async {
    await pumpAppPage(tester, '/icon-manager', const IconManagerPage(),
        size: const Size(430, 2400));
    expect(find.bySemanticsLabel('Icon 1, selected'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Icon 3'));
    await tester.pump();
    expect(find.bySemanticsLabel('Icon 3, selected'), findsOneWidget);
    expect(find.bySemanticsLabel('Icon 1, selected'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Color 4'));
    await tester.pump();
    expect(find.bySemanticsLabel('Color 4, selected'), findsOneWidget);
    await expectSoon(tester, find.bySemanticsLabel('Apply to Category'),
        'Apply to Category');
    await expectSoon(
        tester, find.bySemanticsLabel('Custom color'), 'Custom color');
  });

  testWidgets('Budget plan', (tester) async {
    await pumpAppPage(tester, '/budget-plan', const BudgetPlanPage(),
        size: const Size(430, 2400));
    await expectSoon(tester, find.byTooltip('Edit envelope'), 'Edit envelope');
  });

  testWidgets('Notifications and Sync', (tester) async {
    await pumpAppPage(tester, '/notifications', const NotificationsPage(),
        size: const Size(430, 2400));
    await expectSoon(tester, find.byTooltip('Notification settings'),
        'Notification settings');
    await expectSoon(tester, find.text('Mark all read'), 'Mark all read');
    await expectSoon(
        tester, find.bySemanticsLabel('Alerts notifications'), 'Alerts filter');
    await expectSoon(
        tester, find.bySemanticsLabel('View budget'), 'View budget');

    await pumpAppPage(tester, '/sync-status', const SyncStatusPage(),
        size: const Size(430, 2400));
    await expectSoon(
        tester, find.bySemanticsLabel('Sync when online'), 'Sync when online');
    await expectSoon(tester, find.bySemanticsLabel('Keep mine'), 'Keep mine');
    await tester.tap(find.byTooltip('Dismiss offline banner'));
    await tester.pump();
    expect(find.text('You are offline'), findsNothing);
  });

  group('Profile', () {
    testWidgets('settings rows are explicit placeholders', (tester) async {
      await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2000));
      drainOverflow(tester);
      await expectSoon(tester, find.bySemanticsLabel(RegExp('^Currency')),
          'Currency settings');
      await expectSoon(
          tester, find.bySemanticsLabel('Change Password'), 'Change password');
      await expectSoon(tester, find.bySemanticsLabel(RegExp('^Language')),
          'Language settings');
    });

    testWidgets('biometric toggle is real, persisted and restored',
        (tester) async {
      final storage = FakeSecureStorage();
      await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2000), storage: storage);
      drainOverflow(tester);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect(storage.values['pref_biometric_login'], 'true');

      // a fresh app start with the stored value restores it
      await tester.pumpWidget(const SizedBox());
      await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2000), storage: storage);
      drainOverflow(tester);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    });

    testWidgets('works when secure storage throws (stays in memory)',
        (tester) async {
      await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2000),
          overrides: [
            secureStorageProvider.overrideWithValue(_BrokenStorage()),
          ]);
      drainOverflow(tester);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    });
  });
}

class _BrokenStorage extends FakeSecureStorage {
  @override
  Future<String?> read({
    required String key,
    iOptions,
    aOptions,
    lOptions,
    webOptions,
    mOptions,
    wOptions,
  }) async =>
      throw Exception('no storage');

  @override
  Future<void> write({
    required String key,
    required String? value,
    iOptions,
    aOptions,
    lOptions,
    webOptions,
    mOptions,
    wOptions,
  }) async =>
      throw Exception('no storage');
}
