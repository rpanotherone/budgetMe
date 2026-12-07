import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:spenticals/features/auth/presentation/pages/otp_page.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:spenticals/features/categories/presentation/pages/categories_page.dart';
import 'package:spenticals/features/groups/presentation/pages/create_group_page.dart';
import 'package:spenticals/features/icons/presentation/pages/icon_manager_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_detail_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_members_page.dart';
import 'package:spenticals/features/groups/presentation/pages/groups_page.dart';
import 'package:spenticals/features/groups/presentation/pages/join_group_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/investments/presentation/pages/investments_page.dart';
import 'package:spenticals/features/loans/presentation/pages/loans_page.dart';
import 'package:spenticals/features/notifications/presentation/pages/notifications_page.dart';
import 'package:spenticals/features/reports/presentation/pages/reports_page.dart';
import 'package:spenticals/features/sync/presentation/pages/sync_status_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_fakes.dart';
import '../support/page_harness.dart';

/// R3-4: Flutter textContrastGuideline at 360 px on the routes the tester flagged, both themes.
void main() {
  setUpAll(loadRoboto);
  final ov = [authRepositoryProvider.overrideWithValue(FakeAuthRepository())];

  final contrastPages = <String, Widget Function()>{
    '/forgot-password': () => const ForgotPasswordPage(),
    '/home': () => const HomePage(),
    '/budget-plan': () => const BudgetPlanPage(),
    '/sync-status': () => const SyncStatusPage(),
    '/loans': () => const LoansPage(),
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
    '/categories/sys-groceries/edit': () => const IconManagerPage(categoryId: 'sys-groceries'),
    '/reports': () => const ReportsPage(),
    '/register': () => const RegisterPage(),
    '/otp': () => const OtpPage(),
    '/profile': () => const ProfilePage(),
    '/transactions': () => const TransactionsPage(),
    '/notifications': () => const NotificationsPage(),
    '/investments': () => const InvestmentsPage(),
  };
  for (final p in contrastPages.entries) {
    for (final light in <bool>[false, true]) {
      testWidgets('R3-4 ${p.key} text contrast ${light ? 'light' : 'dark'}',
          (t) async {
        final h = t.ensureSemantics();
        await pumpAppPage(t, p.key, p.value(),
            size: const Size(360, 2400),
            theme: light ? buildLightTheme() : buildDarkTheme(),
            overrides: ov);
        drainOverflow(t);
        // R4-2: OTP is checked as first shown, including the dimmed (inactive) Verify button.
        await expectLater(t, meetsGuideline(textContrastGuideline));
        h.dispose();
      });
    }
  }
}
