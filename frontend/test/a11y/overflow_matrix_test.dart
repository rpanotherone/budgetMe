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
import 'package:spenticals/features/notifications/presentation/pages/notifications_page.dart';
import 'package:spenticals/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:spenticals/features/sync/presentation/pages/sync_status_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_fakes.dart';
import '../support/page_harness.dart';

/// FE-040/041/043/044/045: Phase 1/2 pages must not overflow at phone widths, in landscape, or at large text
/// (real Roboto metrics). No global textScaler clamp: pages scroll or wrap instead.
void main() {
  setUpAll(loadRoboto);

  final pages = <String, Widget Function()>{
    '/': () => const OnboardingPage(),
    '/register': () => const RegisterPage(),
    '/login': () => const RegisterPage(startInLoginMode: true),
    '/otp': () => const OtpPage(),
    '/forgot-password': () => const ForgotPasswordPage(),
    '/home': () => const HomePage(),
    '/transactions': () => const TransactionsPage(),
    '/add-expense': () => const AddExpensePage(),
    '/budget-plan': () => const BudgetPlanPage(),
    '/profile': () => const ProfilePage(),
    '/notifications': () => const NotificationsPage(),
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
    '/sync-status': () => const SyncStatusPage(),
  };

  final cases = <String, (Size, double)>{
    '320x568': (const Size(320, 568), 1.0),
    '360x740': (const Size(360, 740), 1.0),
    '390x844': (const Size(390, 844), 1.0),
    'landscape 844x390': (const Size(844, 390), 1.0),
    '360x740 @1.3x': (const Size(360, 740), 1.3),
    '360x740 @2.0x': (const Size(360, 740), 2.0),
  };

  for (final p in pages.entries) {
    for (final c in cases.entries) {
      testWidgets('${p.key} ${c.key}: no overflow', (tester) async {
        await pumpAppPage(
          tester,
          p.key.startsWith('/login') ? '/login' : p.key,
          p.value(),
          size: c.value.$1,
          textScale: c.value.$2,
          overrides: [
            authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          ],
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
