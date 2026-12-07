import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/auth_interceptor.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/core/security/token_keys.dart';
import 'package:spenticals/core/security/token_store.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';
import '../../support/fake_adapter.dart';

Map<String, dynamic> _me() => <String, dynamic>{
      'data': <String, dynamic>{'id': 'u1', 'email': 'a@b.c'},
    };

Map<String, dynamic> _tok(String a, String r) => <String, dynamic>{
      'data': <String, dynamic>{
        'accessToken': a,
        'refreshToken': r,
        'tokenType': 'Bearer',
        'accessTokenExpiresAt': '2030-01-01T00:00:00Z',
      },
    };

enum _Server { ok, revoked, offline }

/// Real controller + repository + AuthInterceptor, fake HTTP adapter only.
class _Rig {
  _Rig(Map<String, String> initial, {this.server = _Server.ok}) {
    storage = FakeSecureStorage(initial);
    adapter = FakeAdapter((o) async {
      calls.add(o.path);
      if (server == _Server.offline) {
        throw DioException.connectionError(requestOptions: o, reason: 'off');
      }
      if (o.path == ApiEndpoints.authRefreshToken) {
        return server == _Server.revoked
            ? jsonBody(<String, dynamic>{'message': 'revoked'}, 401)
            : jsonBody(_tok('fresh', 'r2'), 200);
      }
      if (o.path == ApiEndpoints.authLogin) {
        return jsonBody(<String, dynamic>{'message': 'bad creds'}, 401);
      }
      if (o.path == ApiEndpoints.authLogout) {
        return jsonBody(<String, dynamic>{'message': 'x'}, 500);
      }
      return o.headers['Authorization'] == 'Bearer fresh'
          ? jsonBody(_me(), 200)
          : jsonBody(_backend401, 401);
    });
    container = ProviderContainer(overrides: [
      secureStorageProvider.overrideWithValue(storage),
      dioProvider.overrideWith((ref) {
        final dio = Dio(BaseOptions(baseUrl: 'http://x'))
          ..httpClientAdapter = adapter;
        final rd = Dio(BaseOptions(baseUrl: 'http://x'))
          ..httpClientAdapter = adapter;
        dio.interceptors.add(AuthInterceptor(
          dio: dio,
          refreshDio: rd,
          tokens: ref.watch(tokenStoreProvider),
          onSessionExpired: () => ref
              .read(authSessionControllerProvider.notifier)
              .handleSessionExpired(),
        ));
        return dio;
      }),
    ]);
  }

  final _Server server;
  late FakeSecureStorage storage;
  late FakeAdapter adapter;
  late ProviderContainer container;
  final List<String> calls = <String>[];
}

// What the backend really returns for a missing/expired/invalid access token (ApiResponse shape).
const Map<String, dynamic> _backend401 = <String, dynamic>{
  'success': false,
  'message': 'Authentication required',
  'data': null,
};

void main() {
  test('startup with no tokens makes no network call', () async {
    final r = _Rig(<String, String>{});
    addTearDown(r.container.dispose);
    expect(
        await r.container.read(authSessionControllerProvider.future), isNull);
    expect(r.calls, isEmpty);
  });

  test('expired access token: refresh then restore, tokens rotated', () async {
    final r = _Rig(<String, String>{
      TokenKeys.accessToken: 'expired',
      TokenKeys.refreshToken: 'r1',
    });
    addTearDown(r.container.dispose);
    final user = await r.container.read(authSessionControllerProvider.future);
    expect(user?.id, 'u1');
    expect(r.storage.values[TokenKeys.accessToken], 'fresh');
    expect(r.storage.values[TokenKeys.refreshToken], 'r2');
    expect(r.calls.where((c) => c == ApiEndpoints.authRefreshToken).length, 1);
  });

  test('revoked refresh token: signed out and tokens cleared', () async {
    final r = _Rig(<String, String>{
      TokenKeys.accessToken: 'expired',
      TokenKeys.refreshToken: 'r1',
    }, server: _Server.revoked);
    addTearDown(r.container.dispose);
    expect(
        await r.container.read(authSessionControllerProvider.future), isNull);
    expect(r.storage.values, isEmpty);
    expect(r.container.read(authSessionControllerProvider).hasError, isFalse);
  });

  test('backend offline: signed out for now but tokens kept', () async {
    final r = _Rig(<String, String>{
      TokenKeys.accessToken: 'expired',
      TokenKeys.refreshToken: 'r1',
    }, server: _Server.offline);
    addTearDown(r.container.dispose);
    expect(
        await r.container.read(authSessionControllerProvider.future), isNull);
    expect(r.storage.values[TokenKeys.accessToken], 'expired');
    expect(r.storage.values[TokenKeys.refreshToken], 'r1');
  });

  test('failed login leaves session AsyncData(null), tokens untouched',
      () async {
    final r = _Rig(<String, String>{});
    addTearDown(r.container.dispose);
    await r.container.read(authSessionControllerProvider.future);
    final ctl = r.container.read(authSessionControllerProvider.notifier);
    await expectLater(
        ctl.login(username: 'u', password: 'p'), throwsA(isA<DioException>()));
    final s = r.container.read(authSessionControllerProvider);
    expect(s, isA<AsyncData<Object?>>());
    expect(s.valueOrNull, isNull);
    expect(r.storage.values, isEmpty);
    expect(r.calls.where((c) => c == ApiEndpoints.authRefreshToken), isEmpty);
  });

  test('failed register does not touch session state', () async {
    final r = _Rig(<String, String>{});
    addTearDown(r.container.dispose);
    await r.container.read(authSessionControllerProvider.future);
    final ctl = r.container.read(authSessionControllerProvider.notifier);
    await expectLater(
      ctl.register(email: 'a@b.c', password: 'pw', fullName: 'A'),
      throwsA(isA<Object>()),
    );
    final s = r.container.read(authSessionControllerProvider);
    expect(s, isA<AsyncData<Object?>>());
    expect(s.valueOrNull, isNull);
  });

  test('logout with backend failing still clears tokens and session', () async {
    final r = _Rig(<String, String>{
      TokenKeys.accessToken: 'fresh',
      TokenKeys.refreshToken: 'r1',
    });
    addTearDown(r.container.dispose);
    expect((await r.container.read(authSessionControllerProvider.future))?.id,
        'u1');
    await r.container.read(authSessionControllerProvider.notifier).logout();
    expect(r.calls, contains(ApiEndpoints.authLogout));
    expect(r.storage.values, isEmpty);
    expect(r.container.read(authSessionControllerProvider).valueOrNull, isNull);
  });
}
