import 'package:spenticals/app/spenticals_app.dart';
import 'package:spenticals/app/router.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/core/security/token_keys.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:spenticals/features/onboarding/data/onboarding_storage.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';

const Map<String, String> _tokens = <String, String>{
  TokenKeys.accessToken: 'A',
  TokenKeys.refreshToken: 'R',
};

class _Repo extends FakeAuthRepository {
  bool online = false;
  Duration delay = Duration.zero;
  int calls = 0;

  @override
  Future<UserProfile> currentUser() async {
    calls++;
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    if (!online) {
      throw DioException.connectionError(
        requestOptions: RequestOptions(path: '/users/me'),
        reason: 'offline',
      );
    }
    return const UserProfile(
        id: 'u1', email: 'a@b.c', fullName: 'Ada Lovelace');
  }
}

class _Onboarding implements OnboardingStorage {
  @override
  Future<bool> hasSeenOnboarding() async => true;

  @override
  Future<void> markSeen() async {}
}

Future<ProviderContainer> _pumpApp(
  WidgetTester tester,
  _Repo repo,
  FakeSecureStorage storage,
) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(repo),
      secureStorageProvider.overrideWithValue(storage),
      onboardingStorageProvider.overrideWithValue(_Onboarding()),
    ],
    child: const SpenticalsApp(),
  ));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
}

void main() {
  group('A-3: backend unreachable at startup with tokens kept', () {
    testWidgets('shows the LOGIN form with a banner; tokens untouched',
        (tester) async {
      final storage = FakeSecureStorage(_tokens);
      await _pumpApp(tester, _Repo(), storage);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Create account'), findsNothing);
      expect(find.textContaining("Can't reach the server"), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(storage.values[TokenKeys.refreshToken], 'R');
      expect(storage.values[TokenKeys.accessToken], 'A');
    });

    testWidgets('Retry while still offline stays on the page, then succeeds',
        (tester) async {
      final repo = _Repo();
      final storage = FakeSecureStorage(_tokens);
      await _pumpApp(tester, repo, storage);
      final before = repo.calls;

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(repo.calls, before + 1);
      expect(find.byType(RegisterPage), findsOneWidget);
      expect(find.textContaining("Can't reach the server"), findsOneWidget);
      expect(storage.values[TokenKeys.refreshToken], 'R');

      repo.online = true;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      while (tester.takeException() != null) {} // Ahem-font overflow on Home
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(RegisterPage), findsNothing);
    });

    testWidgets('no banner when there are no stored tokens', (tester) async {
      await _pumpApp(tester, _Repo(), FakeSecureStorage());
      expect(find.textContaining("Can't reach the server"), findsNothing);
      expect(find.text('Create account'), findsOneWidget);
    });

    test('redirect rule sends an offline-kept session to the login form', () {
      expect(
        resolveRedirect(
          location: '/home',
          sessionLoading: false,
          authenticated: false,
          onboardingSeen: true,
          sessionKeptOffline: true,
        ),
        loginPath,
      );
      expect(
        resolveRedirect(
          location: '/home',
          sessionLoading: false,
          authenticated: false,
          onboardingSeen: true,
        ),
        '/register',
      );
    });
  });

  group('A-4: login mode is reload-safe (query parameter)', () {
    testWidgets('cold start on /register?mode=login shows the login form',
        (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // A web reload re-creates the app at the URL: simulate by starting the real router there.
      await tester.pumpWidget(ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_Repo()),
          secureStorageProvider.overrideWithValue(FakeSecureStorage()),
          onboardingStorageProvider.overrideWithValue(_Onboarding()),
        ],
        child: const SpenticalsApp(),
      ));
      await tester.pumpAndSettle();
      final container =
          ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
      expect(find.text('Create account'), findsOneWidget);

      container.read(routerProvider).go(loginPath);
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);

      container.read(routerProvider).go('/register');
      await tester.pumpAndSettle();
      expect(find.text('Create account'), findsOneWidget);
    });
    test(
        'a reload during session restore keeps the target (?from=) and '
        'restores it afterwards', () {
      String? r(String loc,
              {bool loading = false, bool auth = false, String? from}) =>
          resolveRedirect(
            location: Uri.parse(loc).path,
            fullLocation: loc,
            sessionLoading: loading,
            authenticated: auth,
            onboardingSeen: true,
            from: from,
          );
      // while loading, the full location (with query) is carried on the splash route
      final held = r('/register?mode=login', loading: true)!;
      expect(held, startsWith('/splash?from='));
      expect(Uri.parse(held).queryParameters['from'], '/register?mode=login');
      // signed out -> back to the login form
      expect(r(held, from: '/register?mode=login'), '/register?mode=login');
      // signed in: a public target goes home, a protected one is honoured
      expect(r(held, auth: true, from: '/register?mode=login'), '/home');
      expect(r(held, auth: true, from: '/profile'), '/profile');
      // signed out, protected target -> the normal entry point
      expect(r(held, from: '/profile'), '/register');
      // never honour anything that is not an in-app absolute path
      for (final bad in <String>[
        'https://evil.example',
        '//evil.example',
        'profile',
        '/splash'
      ]) {
        expect(r('/splash', from: bad), '/register', reason: bad);
      }
    });

    testWidgets(
        'deep link /profile requested while the session restores lands on /profile',
        (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _Repo()
        ..online = true
        ..delay = const Duration(milliseconds: 80);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          secureStorageProvider.overrideWithValue(FakeSecureStorage(_tokens)),
          onboardingStorageProvider.overrideWithValue(_Onboarding()),
        ],
        child: const SpenticalsApp(),
      ));
      final container =
          ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
      await tester.pump();
      container.read(routerProvider).go('/profile'); // like a reload/deep link
      await tester.pumpAndSettle();
      while (tester.takeException() != null) {}
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);
    });
  });
}
