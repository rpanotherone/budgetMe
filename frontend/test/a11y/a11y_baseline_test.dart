import 'package:spenticals/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:spenticals/features/categories/presentation/pages/categories_page.dart';
import 'package:spenticals/features/exports/presentation/pages/export_page.dart';
import 'package:spenticals/features/groups/presentation/pages/create_group_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_detail_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_members_page.dart';
import 'package:spenticals/features/groups/presentation/pages/groups_page.dart';
import 'package:spenticals/features/groups/presentation/pages/join_group_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/icons/presentation/pages/icon_manager_page.dart';
import 'package:spenticals/features/investments/presentation/pages/investments_page.dart';
import 'package:spenticals/features/loans/presentation/pages/loans_page.dart';
import 'package:spenticals/features/notifications/presentation/pages/notifications_page.dart';
import 'package:spenticals/features/reports/presentation/pages/reports_page.dart';
import 'package:spenticals/features/sync/presentation/pages/sync_status_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/page_harness.dart';

/// Accessibility baseline for the non-auth pages: text scaling at 360 px must not overflow (real Roboto metrics),
/// and every tap target must be >= 48 dp and labelled.
void main() {
  final pages = <String, Widget Function()>{
    '/home': () => const HomePage(),
    '/transactions': () => const TransactionsPage(),
    '/add-expense': () => const AddExpensePage(),
    '/profile': () => const ProfilePage(),
    '/budget-plan': () => const BudgetPlanPage(),
    '/groups': () => const GroupsPage(),
    '/groups/new': () => const CreateGroupPage(),
    '/groups/join': () => const JoinGroupPage(),
    '/groups/g-family': () => const GroupDetailPage(groupId: 'g-family'),
    '/groups/g-business': () => const GroupDetailPage(groupId: 'g-business'),
    '/groups/g-personal': () => const GroupDetailPage(groupId: 'g-personal'),
    '/groups/g-family/members': () =>
        const GroupMembersPage(groupId: 'g-family'),
    '/groups/g-business/members': () =>
        const GroupMembersPage(groupId: 'g-business'),
    '/categories': () => const CategoriesPage(),
    '/investments': () => const InvestmentsPage(),
    '/loans': () => const LoansPage(),
    '/reports': () => const ReportsPage(),
    '/export': () => const ExportPage(),
    '/categories/sys-groceries/edit': () => const IconManagerPage(categoryId: 'sys-groceries'),
    '/categories/c-missing/edit': () =>
        const IconManagerPage(categoryId: 'c-missing'),
    '/notifications': () => const NotificationsPage(),
    '/sync-status': () => const SyncStatusPage(),
  };

  setUpAll(() async {
    expect(await loadRoboto(), isTrue,
        reason: 'Roboto not found under FLUTTER_ROOT; run via `flutter test`');
  });

  // The four pages named in the owner's accessibility baseline get the full text-scale matrix.
  for (final path in <String>[
    '/home',
    '/transactions',
    '/add-expense',
    '/profile'
  ]) {
    for (final scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('$path @360px text scale $scale: no overflow',
          (tester) async {
        await pumpAppPage(tester, path, pages[path]!(),
            size: const Size(360, 740), textScale: scale);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final entry in pages.entries) {
    testWidgets('${entry.key} @360px: tap targets >= 48dp and labelled',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpAppPage(tester, entry.key, entry.value(),
          size: const Size(360, 740));
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }
}
