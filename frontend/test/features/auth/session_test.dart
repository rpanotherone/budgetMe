import 'package:spenticals/app/spenticals_app.dart';
import 'package:spenticals/app/router.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/core/security/token_keys.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/auth/data/auth_models.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/onboarding/data/onboarding_storage.dart';
import 'package:spenticals/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:spenticals/features/splash/presentation/pages/splash_page.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';
import '../../support/fake_adapter.dart';

const UserProfile _user = UserProfile(id: 'u1', email: 'a@b.c');

class _Repo extends AuthRepository {
  _Repo() : super(Dio());

  Object? currentUserError;
  Object? loginError;
  Object? logoutError;
  int logoutCalls = 0;
  int currentUserCalls = 0;
  Duration currentUserDelay = Duration.zero;

  @override
  Future<UserProfile> currentUser() async {
    currentUserCalls++;
    if (currentUserDelay > Duration.zero) {
      await Future<void>.delayed(currentUserDelay);
    }
    final e = currentUserError;
    if (e != null) {
      throw e;
    }
    return _user;
  }

  @override
  Future<AuthTokenResponse> login({
    required String username,
    required String password,
  }) async {
    final e = loginError;
    if (e != null) {
      throw e;
    }
    return AuthTokenResponse(
      accessToken: 'A',
      refreshToken: 'R',
      tokenType: 'Bearer',
      accessTokenExpiresAt: DateTime.utc(2030),
    );
  }

  @override
  Future<void> logout(String refreshToken) async {
    logoutCalls++;
    final e = logoutError;
    if (e != null) {
      throw e;
    }
  }
}

class _Onboarding implements OnboardingStorage {
  _Onboarding(this.seen);
  bool seen;

  @override
  Future<bool> hasSeenOnboarding() async => seen;

  @override
  Future<void> markSeen() async => seen = true;
}

DioException _dioError(int? status, {bool retried = false}) => DioException(
      requestOptions: RequestOptions(
        path: '/x',
        extra: <String, dynamic>{'auth_retried': retried},
      ),
      response: status == null
          ? null
          : Response<dynamic>(
              requestOptions: RequestOptions(path: '/x'),
              statusCode: status,
            ),
    );

ProviderContainer _container(_Repo repo, FakeSecureStorage storage) {
  final c = ProviderContainer(overrides: [
    authRepositoryProvider.overrideWithValue(repo),
    secureStorageProvider.overrideWithValue(storage),
  ]);
  addTearDown(c.dispose);
  return c;
}

const Map<String, String> _tokens = <String, String>{
  TokenKeys.accessToken: 'A',
  TokenKeys.refreshToken: 'R',
};

void main() {
  group('resolveRedirect', () {
    String? r(String loc,
            {bool loading = false, bool auth = false, bool seen = true}) =>
        resolveRedirect(
          location: loc,
          sessionLoading: loading,
          authenticated: auth,
          onboardingSeen: seen,
        );

    test('loading keeps everything on splash', () {
      expect(r('/home', loading: true), '/splash');
      expect(r('/splash', loading: true), isNull);
    });
    test('splash resolves by auth and onboarding flag', () {
      expect(r('/splash', auth: true), '/home');
      expect(r('/splash'), '/register');
      expect(r('/splash', seen: false), '/');
    });
    test('unauthenticated can reach only public pages', () {
      for (final p in <String>['/', '/register', '/otp', '/forgot-password']) {
        expect(r(p), isNull, reason: p);
      }
      for (final p in <String>[
        '/home',
        '/profile',
        '/budget-plan',
        '/add-expense',
        '/transactions',
        '/reports',
      ]) {
        expect(r(p), '/register', reason: p);
      }
    });
    test('authenticated is bounced off auth pages', () {
      for (final p in <String>['/', '/register', '/otp', '/forgot-password']) {
        expect(r(p, auth: true), '/home', reason: p);
      }
      expect(r('/home', auth: true), isNull);
      expect(r('/budget-plan', auth: true), isNull);
    });
  });

  group('session restore', () {
    test('no tokens -> signed out, no network call', () async {
      final repo = _Repo();
      final c = _container(repo, FakeSecureStorage());
      expect(await c.read(authSessionControllerProvider.future), isNull);
      expect(repo.currentUserCalls, 0);
    });

    test('stored tokens -> profile restored', () async {
      final repo = _Repo();
      final c = _container(repo, FakeSecureStorage(_tokens));
      expect(await c.read(authSessionControllerProvider.future), _user);
    });

    test('first-attempt 401 (refresh failed transiently) keeps tokens',
        () async {
      final repo = _Repo()..currentUserError = _dioError(401);
      final storage = FakeSecureStorage(_tokens);
      final c = _container(repo, storage);
      expect(await c.read(authSessionControllerProvider.future), isNull);
      expect(storage.values, isNotEmpty);
    });

    test('plain 403 (forbidden, not retried) never wipes the session',
        () async {
      final repo = _Repo()..currentUserError = _dioError(403);
      final storage = FakeSecureStorage(_tokens);
      final c = _container(repo, storage);
      expect(await c.read(authSessionControllerProvider.future), isNull);
      expect(storage.values, isNotEmpty);
    });

    test('403 after a refreshed retry clears tokens', () async {
      final repo = _Repo()..currentUserError = _dioError(403, retried: true);
      final storage = FakeSecureStorage(_tokens);
      final c = _container(repo, storage);
      expect(await c.read(authSessionControllerProvider.future), isNull);
      expect(storage.values, isEmpty);
    });

    test('rejected session (401 after refresh) clears tokens', () async {
      final repo = _Repo()..currentUserError = _dioError(401, retried: true);
      final storage = FakeSecureStorage(_tokens);
      final c = _container(repo, storage);
      expect(await c.read(authSessionControllerProvider.future), isNull);
      expect(storage.values, isEmpty);
    });

    test('network error at startup keeps tokens for next launch', () async {
      final repo = _Repo()..currentUserError = _dioError(null);
      final storage = FakeSecureStorage(_tokens);
      final c = _container(repo, storage);
      expect(await c.read(authSessionControllerProvider.future), isNull);
      expect(storage.values, isNotEmpty);
    });

    test('invalidate/rebuild does not throw (no late fields)', () async {
      final c = _container(_Repo(), FakeSecureStorage(_tokens));
      await c.read(authSessionControllerProvider.future);
      c.invalidate(authSessionControllerProvider);
      expect(await c.read(authSessionControllerProvider.future), _user);
      c.invalidate(authSessionControllerProvider);
      expect(await c.read(authSessionControllerProvider.future), _user);
    });
  });

  group('login/logout', () {
    test('failed login throws and leaves session state unchanged', () async {
      final repo = _Repo()..loginError = _dioError(401);
      final c = _container(repo, FakeSecureStorage());
      await c.read(authSessionControllerProvider.future);
      final ctl = c.read(authSessionControllerProvider.notifier);
      await expectLater(
        ctl.login(username: 'u', password: 'p'),
        throwsA(isA<DioException>()),
      );
      final s = c.read(authSessionControllerProvider);
      expect(s.hasError, isFalse);
      expect(s.isLoading, isFalse);
      expect(s.valueOrNull, isNull);
    });

    test('successful login stores tokens and user', () async {
      final storage = FakeSecureStorage();
      final c = _container(_Repo(), storage);
      await c.read(authSessionControllerProvider.future);
      await c
          .read(authSessionControllerProvider.notifier)
          .login(username: 'u', password: 'p');
      expect(c.read(authSessionControllerProvider).valueOrNull, _user);
      expect(storage.values[TokenKeys.accessToken], 'A');
      expect(storage.values[TokenKeys.userId], 'u1');
    });

    test('logout clears local session even when server call fails', () async {
      final repo = _Repo()..logoutError = _dioError(null);
      final storage = FakeSecureStorage(_tokens);
      final c = _container(repo, storage);
      await c.read(authSessionControllerProvider.future);
      await c.read(authSessionControllerProvider.notifier).logout();
      expect(repo.logoutCalls, 1);
      expect(storage.values, isEmpty);
      expect(c.read(authSessionControllerProvider).valueOrNull, isNull);
      expect(c.read(authSessionControllerProvider).hasError, isFalse);
    });
  });

  group('parsing', () {
    test('missing/ill-typed data gives ApiFormatException, friendly text', () {
      expect(() => unwrapData(null), throwsA(isA<ApiFormatException>()));
      expect(() => unwrapData(<String, dynamic>{'data': 'x'}),
          throwsA(isA<ApiFormatException>()));
      expect(
        () => parseData(<String, dynamic>{
          'data': <String, dynamic>{'id': 5},
        }, UserProfile.fromJson),
        throwsA(isA<ApiFormatException>()),
      );
      expect(apiErrorMessage(const ApiFormatException()),
          contains('unexpected response'));
    });

    test('repository maps a malformed body to ApiFormatException', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = FakeAdapter(
          (o) async => jsonBody(<String, dynamic>{'oops': true}, 200),
        );
      await expectLater(
        AuthRepository(dio).currentUser(),
        throwsA(isA<ApiFormatException>()),
      );
    });
  });

  group('router gate (widget)', () {
    Future<ProviderContainer> pumpApp(
      WidgetTester tester, {
      required FakeSecureStorage storage,
      required _Repo repo,
      bool seen = true,
    }) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(repo),
            secureStorageProvider.overrideWithValue(storage),
            onboardingStorageProvider.overrideWithValue(_Onboarding(seen)),
          ],
          child: const SpenticalsApp(),
        ),
      );
      return ProviderScope.containerOf(
          tester.element(find.byType(MaterialApp)));
    }

    testWidgets('shows splash while restoring, then home for returning user',
        (tester) async {
      final repo = _Repo()..currentUserDelay = const Duration(milliseconds: 50);
      await pumpApp(tester, storage: FakeSecureStorage(_tokens), repo: repo);
      await tester.pump();
      expect(find.byType(SplashPage), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(OnboardingPage), findsNothing);
    });

    testWidgets('first-time signed-out user sees onboarding', (tester) async {
      await pumpApp(tester,
          storage: FakeSecureStorage(), repo: _Repo(), seen: false);
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingPage), findsOneWidget);
    });

    testWidgets('returning signed-out user goes to login/register',
        (tester) async {
      await pumpApp(tester, storage: FakeSecureStorage(), repo: _Repo());
      await tester.pumpAndSettle();
      expect(find.byType(RegisterPage), findsOneWidget);
    });

    testWidgets('guards: protected route redirects when signed out',
        (tester) async {
      final c =
          await pumpApp(tester, storage: FakeSecureStorage(), repo: _Repo());
      await tester.pumpAndSettle();
      c.read(routerProvider).go('/budget-plan');
      await tester.pumpAndSettle();
      expect(find.byType(RegisterPage), findsOneWidget);
    });

    testWidgets('guards: auth pages redirect home when signed in',
        (tester) async {
      final c = await pumpApp(tester,
          storage: FakeSecureStorage(_tokens), repo: _Repo());
      await tester.pumpAndSettle();
      c.read(routerProvider).go('/register');
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('session expiry routes back to login', (tester) async {
      final c = await pumpApp(tester,
          storage: FakeSecureStorage(_tokens), repo: _Repo());
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      await c
          .read(authSessionControllerProvider.notifier)
          .handleSessionExpired();
      await tester.pumpAndSettle();
      expect(find.byType(RegisterPage), findsOneWidget);
    });
  });
}
