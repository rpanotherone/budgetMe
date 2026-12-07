import 'package:spenticals/core/network/auth_interceptor.dart';
import 'package:spenticals/core/security/token_keys.dart';
import 'package:spenticals/core/security/token_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';
import '../../support/fake_adapter.dart';

const _refreshPath = '/api/v1/auth/refresh-token';

Map<String, dynamic> _tok(String a, String r) => <String, dynamic>{
      'data': <String, dynamic>{
        'accessToken': a,
        'refreshToken': r,
        'tokenType': 'Bearer',
        'accessTokenExpiresAt': '2030-01-01T00:00:00Z',
      },
    };

enum _Refresh { ok, reject401, server500, network }

class _Env {
  _Env({this.refresh = _Refresh.ok}) {
    storage = FakeSecureStorage(<String, String>{
      TokenKeys.accessToken: 'old',
      TokenKeys.refreshToken: 'r1',
    });
    adapter = FakeAdapter((o) async {
      if (o.path == _refreshPath) {
        refreshCalls++;
        final sent = (o.data as Map)['refreshToken'];
        refreshTokensSeen.add('$sent');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        switch (refresh) {
          case _Refresh.network:
            throw DioException.connectionError(
                requestOptions: o, reason: 'offline');
          case _Refresh.reject401:
            return jsonBody(<String, dynamic>{'message': 'bad'}, 401);
          case _Refresh.server500:
            return jsonBody(<String, dynamic>{'message': 'boom'}, 500);
          case _Refresh.ok:
            // One-time-use refresh token (server GETDEL semantics).
            if (sent != validRefresh) {
              return jsonBody(<String, dynamic>{'message': 'replay'}, 401);
            }
            final issued = nextRefresh;
            validRefresh = issued;
            nextRefresh = 'r3';
            return jsonBody(_tok('new', issued), 200);
        }
      }
      if (o.path == '/boom') {
        return jsonBody(<String, dynamic>{'message': 'x'}, 500);
      }
      if (o.path == '/forbidden') {
        return jsonBody(<String, dynamic>{'message': 'x'}, 403);
      }
      hits[o.path] = (hits[o.path] ?? 0) + 1;
      if (o.headers['Authorization'] == 'Bearer new') {
        // The rotated refresh token must be persisted before the retry fires.
        persistedAtRetry = storage.values[TokenKeys.refreshToken];
        return jsonBody(<String, dynamic>{'data': <String, dynamic>{}}, 200);
      }
      return jsonBody(_backend401, 401);
    });
    dio = Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = adapter;
    final rd = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(AuthInterceptor(
      dio: dio,
      refreshDio: rd,
      tokens: TokenStore(storage),
      onSessionExpired: () async => expired++,
    ));
  }

  final _Refresh refresh;
  late FakeSecureStorage storage;
  late FakeAdapter adapter;
  late Dio dio;
  int refreshCalls = 0;
  int expired = 0;
  final List<String> refreshTokensSeen = <String>[];
  final Map<String, int> hits = <String, int>{};
  String? persistedAtRetry;
  String validRefresh = 'r1';
  String nextRefresh = 'r2';
}

// What the backend really returns for a missing/expired/invalid access token (ApiResponse shape).
const Map<String, dynamic> _backend401 = <String, dynamic>{
  'success': false,
  'message': 'Authentication required',
  'data': null,
};

void main() {
  test('concurrent 401s: exactly one refresh, each request retried once',
      () async {
    final e = _Env();
    final paths = <String>['/a', '/b', '/c', '/d', '/e'];
    final rs = await Future.wait(<Future<Response<dynamic>>>[
      for (final p in paths) e.dio.get<dynamic>(p),
    ]);
    expect(rs.every((r) => r.statusCode == 200), isTrue);
    expect(e.refreshCalls, 1);
    expect(e.refreshTokensSeen, <String>['r1']);
    for (final p in paths) {
      expect(e.hits[p], 2, reason: p); // original 401 + exactly one retry
    }
    expect(e.persistedAtRetry, 'r2');
    expect(e.expired, 0);
  });

  test('sequential 401 after rotation uses the rotated refresh token',
      () async {
    final e = _Env();
    await e.dio.get<dynamic>('/a');
    e.storage.values[TokenKeys.accessToken] = 'stale';
    await e.dio.get<dynamic>('/b');
    expect(e.refreshTokensSeen.last, 'r2');
    expect(e.storage.values[TokenKeys.refreshToken], 'r3');
  });

  test('retried request that 401s again does not loop and keeps tokens',
      () async {
    final e = _Env();
    e.adapter = FakeAdapter((o) async {
      if (o.path == _refreshPath) {
        e.refreshCalls++;
        return jsonBody(_tok('new', 'r2'), 200);
      }
      e.hits[o.path] = (e.hits[o.path] ?? 0) + 1;
      return jsonBody(<String, dynamic>{'message': 'no'}, 401);
    });
    e.dio.httpClientAdapter = e.adapter;
    await expectLater(e.dio.get<dynamic>('/y'), throwsA(isA<DioException>()));
    expect(e.refreshCalls, 1);
    expect(e.hits['/y'], 2);
    expect(e.storage.values[TokenKeys.accessToken], 'new');
  });

  test('refresh rejected by server (401) clears tokens and expires', () async {
    final e = _Env(refresh: _Refresh.reject401);
    await expectLater(e.dio.get<dynamic>('/a'), throwsA(isA<DioException>()));
    expect(e.storage.values, isEmpty);
    expect(e.expired, 1);
  });

  test('refresh failing with a network error keeps tokens, no expiry',
      () async {
    final e = _Env(refresh: _Refresh.network);
    await expectLater(e.dio.get<dynamic>('/a'), throwsA(isA<DioException>()));
    expect(e.storage.values[TokenKeys.refreshToken], 'r1');
    expect(e.storage.values[TokenKeys.accessToken], 'old');
    expect(e.expired, 0);
  });

  test('refresh failing with a transient 5xx keeps tokens, no expiry',
      () async {
    final e = _Env(refresh: _Refresh.server500);
    await expectLater(e.dio.get<dynamic>('/a'), throwsA(isA<DioException>()));
    expect(e.storage.values[TokenKeys.refreshToken], 'r1');
    expect(e.expired, 0);
  });

  test('single-flight state is reset after a failed refresh', () async {
    final e = _Env(refresh: _Refresh.network);
    await expectLater(e.dio.get<dynamic>('/a'), throwsA(isA<DioException>()));
    await expectLater(e.dio.get<dynamic>('/b'), throwsA(isA<DioException>()));
    expect(e.refreshCalls, 2);
  });

  test('every auth endpoint bypasses the interceptor', () async {
    for (final p in <String>[
      '/api/v1/auth/register',
      '/api/v1/auth/login',
      '/api/v1/auth/otp/send',
      '/api/v1/auth/otp/verify',
      '/api/v1/auth/password/forgot',
      '/api/v1/auth/password/reset',
      '/api/v1/auth/logout',
    ]) {
      final e = _Env();
      await expectLater(e.dio.post<dynamic>(p, data: <String, dynamic>{}),
          throwsA(isA<DioException>()),
          reason: p);
      expect(e.refreshCalls, 0, reason: p);
      expect(e.expired, 0, reason: p);
      expect(e.adapter.requests.single.headers.containsKey('Authorization'),
          isFalse,
          reason: p);
    }
  });

  test('non-401 errors pass through untouched', () async {
    final e = _Env();
    for (final p in <String>['/boom', '/forbidden']) {
      await expectLater(
        e.dio.get<dynamic>(p),
        throwsA(isA<DioException>().having(
            (x) => x.response?.statusCode, 'status', p == '/boom' ? 500 : 403)),
      );
    }
    expect(e.refreshCalls, 0);
    expect(e.expired, 0);
    expect(e.storage.values[TokenKeys.refreshToken], 'r1');
  });
}
