// Logout test cases LO-APP-xx (docs/TEST_CASES_LOGIN_LOGOUT.md). Real SpenticalsApp over the in-memory ScriptedAuth backend.
import 'package:spenticals/app/router.dart';
import 'package:spenticals/core/security/token_keys.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';
import '../../support/scripted_auth.dart';

void main() {
  late FakeSecureStorage storage;
  late ScriptedAuth repo;

  setUp(() {
    // The real onboarding flag lives in the same secure storage as the tokens.
    storage = FakeSecureStorage(<String, String>{'onboarding_seen': 'true'});
    repo = ScriptedAuth(storage)
      ..addUser('ada@example.com', 'Password123!', name: 'Ada Lovelace')
      ..addUser('bob@example.com', 'Password456!', name: 'Bob Builder');
  });

  Future<void> loginAs(WidgetTester tester, String email, String pw) async {
    if (find.text('Already have an account? Log in').evaluate().isNotEmpty) {
      await tester.tap(find.text('Already have an account? Log in'));
      await tester.pumpAndSettle();
    }
    await fillLogin(tester, email, pw);
    await tester.tap(find.widgetWithText(TextButton, 'Log In'));
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);
  }

  Future<void> openProfile(WidgetTester tester, ProviderContainer c) async {
    c.read(routerProvider).go('/profile');
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);
  }

  Future<void> signOut(WidgetTester tester) async {
    final button = find.text('Sign Out');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);
  }

  Future<ProviderContainer> signedInOnProfile(WidgetTester tester,
      {String email = 'ada@example.com', String pw = 'Password123!'}) async {
    final c = await pumpScriptedApp(tester, repo, storage);
    await loginAs(tester, email, pw);
    await openProfile(tester, c);
    return c;
  }

  testWidgets(
      'LO-APP-01 Sign Out calls the API with the stored refresh token, clears secure storage (only onboarding_seen stays)',
      (tester) async {
    await signedInOnProfile(tester);
    final refresh = storage.values[TokenKeys.refreshToken]!;
    expect(find.text('Ada Lovelace'), findsWidgets);

    await signOut(tester);

    expect(repo.logoutTokens, <String>[refresh]);
    expect(repo.refreshOwners.containsKey(refresh), isFalse,
        reason: 'server session revoked');
    expect(storage.values.keys.toSet(), <String>{'onboarding_seen'});
  });

  testWidgets(
      'LO-APP-02 session state becomes signed-out (AsyncData(null)), no error',
      (tester) async {
    final c = await signedInOnProfile(tester);
    expect(c.read(authSessionControllerProvider).valueOrNull, isNotNull);
    await signOut(tester);
    final s = c.read(authSessionControllerProvider);
    expect(s.valueOrNull, isNull);
    expect(s.hasError, isFalse);
    expect(s.isLoading, isFalse);
  });

  testWidgets(
      'LO-APP-03 after Sign Out the user lands on the register/login page, not Home',
      (tester) async {
    await signedInOnProfile(tester);
    await signOut(tester);
    expect(find.byType(RegisterPage), findsOneWidget);
    expect(find.byType(ProfilePage), findsNothing);
    expect(find.byType(HomePage), findsNothing);
  });

  testWidgets(
      'LO-APP-04 after Sign Out every protected route (back/history/deep link) redirects to login',
      (tester) async {
    final c = await signedInOnProfile(tester);
    await signOut(tester);
    final router = c.read(routerProvider);
    for (final p in <String>[
      '/home',
      '/profile',
      '/transactions',
      '/budget-plan',
      '/groups',
      '/reports',
      '/loans',
    ]) {
      router.go(p);
      await tester.pumpAndSettle();
      expect(find.byType(RegisterPage), findsOneWidget, reason: p);
    }
    // browser-back style navigation: pop must not reveal a protected page either
    if (router.canPop()) {
      router.pop();
      await tester.pumpAndSettle();
    }
    expect(find.byType(HomePage), findsNothing);
    expect(find.byType(ProfilePage), findsNothing);
  });

  testWidgets(
      'LO-APP-05 reload after Sign Out stays signed out (no tokens -> no restore call, login page shown)',
      (tester) async {
    await signedInOnProfile(tester);
    await signOut(tester);
    await tester.pumpWidget(const SizedBox());
    final before = repo.currentUserCalls;
    await pumpScriptedApp(tester, repo, storage);
    expect(find.byType(RegisterPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
    expect(repo.currentUserCalls, before, reason: 'nothing to restore');
  });

  testWidgets(
      'LO-APP-06 Sign Out while the backend is down still clears local state and signs out',
      (tester) async {
    final c = await signedInOnProfile(tester);
    repo.offline = true;
    await signOut(tester);
    expect(repo.logoutTokens, hasLength(1), reason: 'attempted');
    expect(storage.values.keys.toSet(), <String>{'onboarding_seen'});
    expect(c.read(authSessionControllerProvider).valueOrNull, isNull);
    expect(find.byType(RegisterPage), findsOneWidget);
    expect(find.textContaining('Could not connect'), findsNothing,
        reason: 'no scary error for a best-effort logout');
  });

  testWidgets(
      'LO-APP-07 Sign Out when the API answers 500/503 behaves the same (local session ends)',
      (tester) async {
    repo.logoutError =
        ScriptedAuth.error(503, 'Service temporarily unavailable.');
    await signedInOnProfile(tester);
    await signOut(tester);
    expect(storage.values.keys.toSet(), <String>{'onboarding_seen'});
    expect(find.byType(RegisterPage), findsOneWidget);
  });

  testWidgets(
      'LO-APP-08 logout, then login as a DIFFERENT user shows the new user, no stale profile',
      (tester) async {
    final c = await signedInOnProfile(tester);
    expect(find.text('Ada Lovelace'), findsWidgets);
    await signOut(tester);
    expect(find.text('Ada Lovelace'), findsNothing);

    await loginAs(tester, 'bob@example.com', 'Password456!');
    expect(find.byType(HomePage), findsOneWidget);
    await openProfile(tester, c);
    expect(find.text('Bob Builder'), findsWidgets);
    expect(find.text('Ada Lovelace'), findsNothing);
    expect(find.textContaining('ada@example.com'), findsNothing);
    expect(storage.values[TokenKeys.userId], 'id-bob@example.com');
  });

  testWidgets(
      'LO-APP-09 double Sign Out / logout() with no tokens is harmless and makes no server call',
      (tester) async {
    final c = await signedInOnProfile(tester);
    await signOut(tester);
    final calls = repo.logoutTokens.length;
    await c.read(authSessionControllerProvider.notifier).logout();
    await c.read(authSessionControllerProvider.notifier).logout();
    await tester.pumpAndSettle();
    expect(repo.logoutTokens.length, calls,
        reason: 'no refresh token -> nothing to revoke');
    expect(c.read(authSessionControllerProvider).valueOrNull, isNull);
    expect(find.byType(RegisterPage), findsOneWidget);
  });

  testWidgets(
      'LO-APP-10 logout clears the stale user id too (nothing identifying survives)',
      (tester) async {
    await signedInOnProfile(tester);
    expect(storage.values.containsKey(TokenKeys.userId), isTrue);
    await signOut(tester);
    for (final k in <String>[
      TokenKeys.accessToken,
      TokenKeys.refreshToken,
      TokenKeys.tokenExpiry,
      TokenKeys.userId,
    ]) {
      expect(storage.values.containsKey(k), isFalse, reason: k);
    }
  });

  testWidgets(
      'LO-APP-11 logging out one device does not end another: the other session\'s refresh token stays valid server-side',
      (tester) async {
    await signedInOnProfile(tester);
    // a second "device" logs in as the same user directly against the backend
    final other =
        await repo.login(username: 'ada@example.com', password: 'Password123!');
    await signOut(tester);
    expect(repo.refreshOwners.containsKey(other.refreshToken), isTrue);
  });

  testWidgets(
      'LO-APP-12 server-side session expiry (refresh rejected) signs out and routes to login without calling logout',
      (tester) async {
    final c = await signedInOnProfile(tester);
    await c.read(authSessionControllerProvider.notifier).handleSessionExpired();
    await tester.pumpAndSettle();
    expect(find.byType(RegisterPage), findsOneWidget);
    expect(storage.values.keys.toSet(), <String>{'onboarding_seen'});
    expect(repo.logoutTokens, isEmpty);
  });

  testWidgets(
      'LO-APP-13 repeated sign-in / sign-out cycles leave exactly one live server session',
      (tester) async {
    final c = await signedInOnProfile(tester);
    for (var i = 0; i < 3; i++) {
      await signOut(tester);
      expect(find.byType(RegisterPage), findsOneWidget);
      await loginAs(tester, 'ada@example.com', 'Password123!');
      await openProfile(tester, c);
      expect(find.byType(ProfilePage), findsOneWidget);
    }
    expect(repo.refreshOwners.length, 1,
        reason: 'only the live session remains');
  });
}
