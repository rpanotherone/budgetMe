import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/categories/presentation/pages/categories_page.dart';
import 'package:spenticals/features/groups/presentation/pages/create_group_page.dart';
import 'package:spenticals/features/icons/presentation/pages/icon_manager_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_detail_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_members_page.dart';
import 'package:spenticals/features/groups/presentation/pages/groups_page.dart';
import 'package:spenticals/features/groups/presentation/pages/join_group_page.dart';
import 'package:spenticals/features/investments/presentation/pages/investments_page.dart';
import 'package:spenticals/features/loans/presentation/pages/loans_page.dart';
import 'package:spenticals/features/notifications/presentation/pages/notifications_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_fakes.dart';
import '../support/page_harness.dart';

/// R3-3: overflow at 320x568 with 2.0x text, both themes (tester round 3).
void main() {
  setUpAll(loadRoboto);
  final ov = [authRepositoryProvider.overrideWithValue(FakeAuthRepository())];

  final overflowPages = <String, Widget Function()>{
    '/register': () => const RegisterPage(),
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
    '/investments': () => const InvestmentsPage(),
    '/loans': () => const LoansPage(),
    // R4-1
    '/forgot-password': () => const ForgotPasswordPage(),
  };
  for (final p in overflowPages.entries) {
    for (final light in <bool>[false, true]) {
      testWidgets('R3-3 ${p.key} 320x568 @2.0 ${light ? 'light' : 'dark'}',
          (t) async {
        await pumpAppPage(t, p.key, p.value(),
            size: const Size(320, 568),
            textScale: 2.0,
            theme: light ? buildLightTheme() : buildDarkTheme(),
            overrides: ov);
        final e = t.takeException();
        expect(e, isNull, reason: e is FlutterError ? e.toStringDeep() : '$e');
      });
    }
  }
}
