import 'package:spenticals/core/network/auth_interceptor.dart';
import 'package:spenticals/core/security/token_keys.dart';
import 'package:spenticals/core/security/token_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';
import '../../support/fake_adapter.dart';

Map<String, dynamic> _tokens(String a, String r) => <String, dynamic>{
      'data': <String, dynamic>{
        'accessToken': a,
        'refreshToken': r,
        'tokenType': 'Bearer',
        'accessTokenExpiresAt': '2030-01-01T00:00:00Z',
      },
    };

// What the backend really returns for a missing/expired/invalid access token (ApiResponse shape).
const Map<String, dynamic> _backend401 = <String, dynamic>{
  'success': false,
  'message': 'Authentication required',
  'data': null,
};

void main() {
  late FakeSecureStorage storage;
  late int refreshCalls;
  late int expired;
  late bool refreshFails;
  late FakeAdapter adapter;
  late Dio dio;
  late List<Object?> seenAuth;

  setUp(() {
    storage = FakeSecureStorage(<String, String>{
      TokenKeys.accessToken: 'old',
      TokenKeys.refreshToken: 'r1',
    });
    refreshCalls = 0;
    seenAuth = <Object?>[];
    expired = 0;
    refreshFails = false;
    adapter = FakeAdapter((o) async {
      if (o.path == '/api/v1/auth/refresh-token') {
        refreshCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return refreshFails
            ? jsonBody(<String, dynamic>{'message': 'bad'}, 401)
            : jsonBody(_tokens('new', 'r2'), 200);
      }
      if (o.path == '/api/v1/auth/login') {
        return jsonBody(<String, dynamic>{'message': 'nope'}, 401);
      }
      seenAuth.add(o.headers['Authorization']);
      final ok = o.headers['Authorization'] == 'Bearer new';
      return ok
          ? jsonBody(<String, dynamic>{'data': <String, dynamic>{}}, 200)
          : jsonBody(_backend401, 401);
    });
    dio = Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = adapter;
    final refreshDio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        dio: dio,
        refreshDio: refreshDio,
        tokens: TokenStore(storage),
        onSessionExpired: () async => expired++,
      ),
    );
  });

  test('attaches bearer token automatically', () async {
    await dio.get<dynamic>('/api/v1/users/me');
    expect(seenAuth.first, 'Bearer old');
  });

  test('401 triggers one refresh, retries once with new token', () async {
    final r = await dio.get<dynamic>('/api/v1/users/me');
    expect(r.statusCode, 200);
    expect(refreshCalls, 1);
    expect(storage.values[TokenKeys.accessToken], 'new');
    expect(storage.values[TokenKeys.refreshToken], 'r2');
    expect(
        adapter.requests.where((o) => o.path == '/api/v1/users/me').length, 2);
  });

  test('concurrent 401s share a single refresh', () async {
    final results = await Future.wait(<Future<Response<dynamic>>>[
      dio.get<dynamic>('/a'),
      dio.get<dynamic>('/b'),
      dio.get<dynamic>('/c'),
    ]);
    expect(results.every((r) => r.statusCode == 200), isTrue);
    expect(refreshCalls, 1);
  });

  test('refresh failure clears session and surfaces the 401', () async {
    refreshFails = true;
    await expectLater(
      dio.get<dynamic>('/api/v1/users/me'),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'status', 401)),
    );
    expect(refreshCalls, 1);
    expect(expired, 1);
    expect(storage.values.containsKey(TokenKeys.accessToken), isFalse);
    expect(storage.values.containsKey(TokenKeys.refreshToken), isFalse);
  });

  test('no refresh token expires session without calling refresh', () async {
    storage.values.remove(TokenKeys.refreshToken);
    await expectLater(dio.get<dynamic>('/x'), throwsA(isA<DioException>()));
    expect(refreshCalls, 0);
    expect(expired, 1);
  });

  test('auth endpoints are not intercepted (no loop, no header)', () async {
    await expectLater(
      dio.post<dynamic>('/api/v1/auth/login', data: <String, dynamic>{}),
      throwsA(isA<DioException>()),
    );
    expect(refreshCalls, 0);
    expect(expired, 0);
    expect(
        adapter.requests.single.headers.containsKey('Authorization'), isFalse);
  });

  test('a retried request that 401s again does not loop', () async {
    adapter = FakeAdapter((o) async {
      if (o.path == '/api/v1/auth/refresh-token') {
        refreshCalls++;
        return jsonBody(_tokens('new', 'r2'), 200);
      }
      return jsonBody(<String, dynamic>{'message': 'no'}, 401);
    });
    dio.httpClientAdapter = adapter;
    await expectLater(dio.get<dynamic>('/y'), throwsA(isA<DioException>()));
    expect(refreshCalls, 1);
    expect(adapter.requests.where((o) => o.path == '/y').length, 2);
  });
}
