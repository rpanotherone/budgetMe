// Controller / interceptor level cases (LI-CTL-xx, LO-CTL-xx) for docs/TEST_CASES_LOGIN_LOGOUT.md.
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/auth_interceptor.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/core/security/token_keys.dart';
import 'package:spenticals/core/security/token_store.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';
import '../../support/fake_adapter.dart';
import '../../support/scripted_auth.dart';

void main() {
  late FakeSecureStorage storage;
  late ScriptedAuth repo;
  late ProviderContainer c;

  setUp(() {
    storage = FakeSecureStorage(<String, String>{'onboarding_seen': 'true'});
    repo = ScriptedAuth(storage)
      ..addUser('ada@example.com', 'Password123!', name: 'Ada')
      ..addUser('bob@example.com', 'Password456!', name: 'Bob');
    c = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(repo),
      secureStorageProvider.overrideWithValue(storage),
    ]);
    addTearDown(c.dispose);
  });

  AuthSessionController ctl() => c.read(authSessionControllerProvider.notifier);

  group('login', () {
    test(
        'LI-CTL-01 success stores access, refresh, expiry and user id; state holds the profile',
        () async {
      await c.read(authSessionControllerProvider.future);
      await ctl().login(username: 'ada@example.com', password: 'Password123!');
      expect(c.read(authSessionControllerProvider).valueOrNull?.email,
          'ada@example.com');
      expect(storage.values[TokenKeys.accessToken], isNotEmpty);
      expect(storage.values[TokenKeys.refreshToken], isNotEmpty);
      expect(storage.values[TokenKeys.tokenExpiry], contains('2030'));
      expect(storage.values[TokenKeys.userId], 'id-ada@example.com');
    });

    test(
        'LI-CTL-02 bad credentials throw, leave state AsyncData(null) and storage untouched',
        () async {
      await c.read(authSessionControllerProvider.future);
      await expectLater(
          ctl().login(username: 'ada@example.com', password: 'bad'),
          throwsA(isA<DioException>()));
      final s = c.read(authSessionControllerProvider);
      expect(s.hasError, isFalse);
      expect(s.valueOrNull, isNull);
      expect(storage.values.keys.toSet(), <String>{'onboarding_seen'});
    });

    test(
        'LI-CTL-03 tokens saved but /users/me fails right after login: tokens are rolled back, error rethrown',
        () async {
      await c.read(authSessionControllerProvider.future);
      repo.offline = false;
      // login succeeds, profile load fails (a stale access owner table makes currentUser 401)
      final failing = ProviderContainer(overrides: [
        authRepositoryProvider.overrideWithValue(
            _ProfileFails(storage)..addUser('ada@example.com', 'Password123!')),
        secureStorageProvider.overrideWithValue(storage),
      ]);
      addTearDown(failing.dispose);
      await failing.read(authSessionControllerProvider.future);
      await expectLater(
          failing
              .read(authSessionControllerProvider.notifier)
              .login(username: 'ada@example.com', password: 'Password123!'),
          throwsA(isA<DioException>()));
      expect(storage.values.containsKey(TokenKeys.accessToken), isFalse);
      expect(storage.values.containsKey(TokenKeys.refreshToken), isFalse);
      expect(failing.read(authSessionControllerProvider).valueOrNull, isNull);
    });

    test(
        'LI-CTL-04 OTP login: tokens -> signed in; verified without account -> returns false, not signed in',
        () async {
      repo.otpToIssue = '123456';
      await c.read(authSessionControllerProvider.future);
      expect(
          await ctl()
              .loginWithOtp(destination: 'stranger@example.com', otp: '123456'),
          isFalse);
      expect(c.read(authSessionControllerProvider).valueOrNull, isNull);
      expect(storage.values.containsKey(TokenKeys.accessToken), isFalse);

      expect(
          await ctl()
              .loginWithOtp(destination: 'ada@example.com', otp: '123456'),
          isTrue);
      expect(c.read(authSessionControllerProvider).valueOrNull?.email,
          'ada@example.com');
    });

    test('LI-CTL-05 wrong OTP throws and does not change state', () async {
      repo.otpToIssue = '123456';
      await c.read(authSessionControllerProvider.future);
      await expectLater(
          ctl().loginWithOtp(destination: 'ada@example.com', otp: '654321'),
          throwsA(isA<DioException>()));
      expect(c.read(authSessionControllerProvider).valueOrNull, isNull);
    });

    test(
        'LI-CTL-06 a second login replaces the first user completely (no stale tokens / user)',
        () async {
      await c.read(authSessionControllerProvider.future);
      await ctl().login(username: 'ada@example.com', password: 'Password123!');
      final adaRefresh = storage.values[TokenKeys.refreshToken];
      await ctl().login(username: 'bob@example.com', password: 'Password456!');
      expect(c.read(authSessionControllerProvider).valueOrNull?.email,
          'bob@example.com');
      expect(storage.values[TokenKeys.userId], 'id-bob@example.com');
      expect(storage.values[TokenKeys.refreshToken], isNot(adaRefresh));
    });

    test('LI-CTL-07 successful login clears the "session kept offline" flag',
        () async {
      c.read(sessionKeptOfflineProvider.notifier).state = true;
      await c.read(authSessionControllerProvider.future);
      await ctl().login(username: 'ada@example.com', password: 'Password123!');
      expect(c.read(sessionKeptOfflineProvider), isFalse);
    });
  });

  group('logout', () {
    test(
        'LO-CTL-01 logout sends the stored refresh token once, then clears tokens and state',
        () async {
      await c.read(authSessionControllerProvider.future);
      await ctl().login(username: 'ada@example.com', password: 'Password123!');
      final r = storage.values[TokenKeys.refreshToken]!;
      await ctl().logout();
      expect(repo.logoutTokens, <String>[r]);
      expect(storage.values.keys.toSet(), <String>{'onboarding_seen'});
      expect(c.read(authSessionControllerProvider).valueOrNull, isNull);
    });

    test(
        'LO-CTL-02 logout without any stored refresh token makes no network call but still signs out',
        () async {
      await c.read(authSessionControllerProvider.future);
      await ctl().logout();
      expect(repo.logoutTokens, isEmpty);
      expect(c.read(authSessionControllerProvider).valueOrNull, isNull);
    });

    test(
        'LO-CTL-03 logout with an empty-string refresh token makes no network call',
        () async {
      storage.values[TokenKeys.refreshToken] = '';
      await c.read(authSessionControllerProvider.future);
      await ctl().logout();
      expect(repo.logoutTokens, isEmpty);
      expect(storage.values.containsKey(TokenKeys.refreshToken), isFalse);
    });

    test(
        'LO-CTL-04 every kind of server failure (offline, 401, 500, 503) is swallowed; local session ends',
        () async {
      for (final err in <Object?>[
        null, // offline flag below
        ScriptedAuth.error(401, 'x'),
        ScriptedAuth.error(500, 'x'),
        ScriptedAuth.error(503, 'x'),
        StateError('boom'),
      ]) {
        storage.values[TokenKeys.refreshToken] = 'r';
        storage.values[TokenKeys.accessToken] = 'a';
        repo.offline = err == null;
        repo.logoutError = err;
        await ctl().logout();
        expect(storage.values.keys.toSet(), <String>{'onboarding_seen'},
            reason: '$err');
        expect(c.read(authSessionControllerProvider).valueOrNull, isNull);
      }
    });

    test('LO-CTL-05 two concurrent logouts do not throw and end signed out',
        () async {
      await c.read(authSessionControllerProvider.future);
      await ctl().login(username: 'ada@example.com', password: 'Password123!');
      await Future.wait(<Future<void>>[ctl().logout(), ctl().logout()]);
      expect(c.read(authSessionControllerProvider).valueOrNull, isNull);
      expect(storage.values.keys.toSet(), <String>{'onboarding_seen'});
    });

    test(
        'LO-CTL-06 logout then restore (new container, same storage) finds nothing to restore',
        () async {
      await c.read(authSessionControllerProvider.future);
      await ctl().login(username: 'ada@example.com', password: 'Password123!');
      await ctl().logout();
      final calls = repo.currentUserCalls;
      final c2 = ProviderContainer(overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        secureStorageProvider.overrideWithValue(storage),
      ]);
      addTearDown(c2.dispose);
      expect(await c2.read(authSessionControllerProvider.future), isNull);
      expect(repo.currentUserCalls, calls);
    });

    test(
        'LO-CTL-07 handleSessionExpired clears tokens and signs out without calling the server',
        () async {
      await c.read(authSessionControllerProvider.future);
      await ctl().login(username: 'ada@example.com', password: 'Password123!');
      await ctl().handleSessionExpired();
      expect(repo.logoutTokens, isEmpty);
      expect(storage.values.keys.toSet(), <String>{'onboarding_seen'});
      expect(c.read(authSessionControllerProvider).valueOrNull, isNull);
    });
  });

  group('AuthInterceptor (login/logout related)', () {
    Dio build(FakeAdapter adapter, FakeSecureStorage st, List<String> expired) {
      final dio = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = adapter;
      final rd = Dio(BaseOptions(baseUrl: 'http://x'))
        ..httpClientAdapter = adapter;
      dio.interceptors.add(AuthInterceptor(
        dio: dio,
        refreshDio: rd,
        tokens: TokenStore(st),
        onSessionExpired: () async => expired.add('expired'),
      ));
      return dio;
    }

    test(
        'LI-CTL-08 login and logout requests carry no Authorization header and a 401 on them never triggers a refresh',
        () async {
      final st = FakeSecureStorage(<String, String>{
        TokenKeys.accessToken: 'A',
        TokenKeys.refreshToken: 'R',
      });
      final paths = <String>[];
      final headers = <Map<String, dynamic>>[];
      final adapter = FakeAdapter((o) async {
        paths.add(o.path);
        headers.add(Map<String, dynamic>.of(o.headers));
        return jsonBody(<String, dynamic>{'message': 'no'}, 401);
      });
      final dio = build(adapter, st, <String>[]);
      for (final p in <String>[
        ApiEndpoints.authLogin,
        ApiEndpoints.authLogout,
      ]) {
        await expectLater(dio.post<dynamic>(p, data: <String, dynamic>{}),
            throwsA(isA<DioException>()));
      }
      expect(paths, <String>[ApiEndpoints.authLogin, ApiEndpoints.authLogout]);
      expect(paths, isNot(contains(ApiEndpoints.authRefreshToken)));
      for (final h in headers) {
        expect(h.containsKey('Authorization'), isFalse);
      }
      expect(st.values[TokenKeys.refreshToken], 'R',
          reason: 'tokens untouched');
    });

    test(
        'LI-CTL-09 three parallel requests with an expired access token trigger exactly ONE refresh (single flight) and all succeed',
        () async {
      final st = FakeSecureStorage(<String, String>{
        TokenKeys.accessToken: 'old',
        TokenKeys.refreshToken: 'r1',
      });
      var refreshes = 0;
      final adapter = FakeAdapter((o) async {
        if (o.path == ApiEndpoints.authRefreshToken) {
          refreshes++;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return jsonBody(<String, dynamic>{
            'data': <String, dynamic>{
              'accessToken': 'new',
              'refreshToken': 'r2',
              'tokenType': 'Bearer',
              'accessTokenExpiresAt': '2030-01-01T00:00:00Z',
            },
          }, 200);
        }
        return o.headers['Authorization'] == 'Bearer new'
            ? jsonBody(<String, dynamic>{'data': <String, dynamic>{}}, 200)
            : jsonBody(
                <String, dynamic>{'message': 'Authentication required'}, 401);
      });
      final dio = build(adapter, st, <String>[]);
      final res = await Future.wait(<Future<Response<dynamic>>>[
        dio.get<dynamic>('/api/v1/users/me'),
        dio.get<dynamic>('/api/v1/users/me'),
        dio.get<dynamic>('/api/v1/users/me'),
      ]);
      expect(res.map((r) => r.statusCode), everyElement(200));
      expect(refreshes, 1);
      expect(st.values[TokenKeys.refreshToken], 'r2');
    });

    test(
        'LO-CTL-08 revoked refresh token (logged out elsewhere): refresh 401 clears tokens and reports the session as expired',
        () async {
      final st = FakeSecureStorage(<String, String>{
        TokenKeys.accessToken: 'old',
        TokenKeys.refreshToken: 'revoked',
      });
      final expired = <String>[];
      final adapter = FakeAdapter((o) async => jsonBody(
          <String, dynamic>{'message': 'Refresh token is invalid or expired'},
          401));
      final dio = build(adapter, st, expired);
      await expectLater(
          dio.get<dynamic>('/api/v1/users/me'), throwsA(isA<DioException>()));
      expect(st.values.containsKey(TokenKeys.refreshToken), isFalse);
      expect(st.values.containsKey(TokenKeys.accessToken), isFalse);
      expect(expired, isNotEmpty);
    });
  });
}

/// Login works, but the follow-up GET /users/me fails.
class _ProfileFails extends ScriptedAuth {
  _ProfileFails(super.storage);

  @override
  Future<UserProfile> currentUser() async {
    throw ScriptedAuth.error(500, 'boom');
  }
}
