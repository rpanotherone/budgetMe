import 'package:spenticals/app/spenticals_app.dart';
import 'package:spenticals/app/router.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/groups/presentation/pages/create_group_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_detail_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_members_page.dart';
import 'package:spenticals/features/groups/presentation/pages/groups_page.dart';
import 'package:spenticals/features/groups/presentation/pages/join_group_page.dart';
import 'package:spenticals/features/onboarding/data/onboarding_storage.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';
import '../../support/groups_fakes.dart';
import '../../support/scripted_auth.dart';

class _SignedIn extends AuthSessionController {
  @override
  Future<UserProfile?> build() async =>
      const UserProfile(id: '1', email: 'ada@example.com', fullName: 'Ada');
}

class _SignedOut extends AuthSessionController {
  @override
  Future<UserProfile?> build() async => null;
}

/// The real router and app shell, with the session and the groups repository faked.
Future<ProviderContainer> _pumpApp(
  WidgetTester tester, {
  required bool signedIn,
}) async {
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      authSessionControllerProvider
          .overrideWith(() => signedIn ? _SignedIn() : _SignedOut()),
      secureStorageProvider.overrideWithValue(FakeSecureStorage()),
      onboardingStorageProvider.overrideWithValue(SeenOnboarding(true)),
      ...groupsOverrides(),
    ],
    child: const SpenticalsApp(),
  ));
  await tester.pumpAndSettle();
  drainLayoutExceptions(tester);
  return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
}

void main() {
  group('signed in: every Groups route resolves to its own page', () {
    testWidgets('/groups, /groups/new, /groups/join, detail, members',
        (tester) async {
      final c = await _pumpApp(tester, signedIn: true);
      final router = c.read(routerProvider);

      Future<void> go(String path) async {
        router.go(path);
        await tester.pumpAndSettle();
        drainLayoutExceptions(tester);
      }

      await go('/groups');
      expect(find.byType(GroupsPage), findsOneWidget);

      // Static segments win over :id: /groups/new is never read as a group id.
      await go('/groups/new');
      expect(find.byType(CreateGroupPage), findsOneWidget);
      expect(find.byType(GroupDetailPage), findsNothing);

      await go('/groups/join');
      expect(find.byType(JoinGroupPage), findsOneWidget);

      await go('/groups/join?code=k7m2qx9wh4tb');
      expect(find.text('K7M2QX9WH4TB'), findsOneWidget);

      await go('/groups/g-family');
      expect(find.byType(GroupDetailPage), findsOneWidget);
      expect(find.text('K7M2QX9WH4TB'), findsOneWidget);

      await go('/groups/g-family/members');
      expect(find.byType(GroupMembersPage), findsOneWidget);
      expect(find.text('Priya Sharma'), findsOneWidget);
    });

    testWidgets('deep link to a missing group lands on the list with a message',
        (tester) async {
      final c = await _pumpApp(tester, signedIn: true);
      c.read(routerProvider).go('/groups/not-mine');
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      expect(find.byType(GroupsPage), findsOneWidget);
      expect(find.text('That group is no longer available to you.'),
          findsOneWidget);
    });

    testWidgets('group row on Profile reaches the list', (tester) async {
      final c = await _pumpApp(tester, signedIn: true);
      c.read(routerProvider).go('/profile');
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      await tester.ensureVisible(find.text('Groups & splits'));
      await tester.tap(find.text('Groups & splits'));
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      expect(find.byType(GroupsPage), findsOneWidget);
      expect(find.text('Sharma family'), findsOneWidget);
    });
  });

  group('signed out: the default-deny guard covers every Groups route', () {
    for (final path in <String>[
      '/groups',
      '/groups/new',
      '/groups/join',
      '/groups/join?code=K7M2QX9WH4TB',
      '/groups/g-family',
      '/groups/g-family/members',
    ]) {
      testWidgets(path, (tester) async {
        final c = await _pumpApp(tester, signedIn: false);
        c.read(routerProvider).go(path);
        await tester.pumpAndSettle();
        drainLayoutExceptions(tester);
        expect(find.byType(RegisterPage), findsOneWidget);
        expect(find.byType(GroupsPage), findsNothing);
        expect(find.byType(GroupDetailPage), findsNothing);
        expect(find.byType(CreateGroupPage), findsNothing);
      });
    }
  });
}
