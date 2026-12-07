import 'package:spenticals/core/network/redacting_log_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_adapter.dart';

Future<String> _logOf(
  Object? requestBody,
  Map<String, dynamic> responseBody, {
  String? contentType,
  int status = 200,
}) async {
  final lines = <String>[];
  final dio = Dio(BaseOptions(baseUrl: 'http://x'))
    ..httpClientAdapter =
        FakeAdapter((o) async => jsonBody(responseBody, status))
    ..interceptors.add(RedactingLogInterceptor(sink: lines.add));
  try {
    await dio.post<dynamic>('/p',
        data: requestBody, options: Options(contentType: contentType));
  } on DioException catch (_) {}
  return lines.join('\n');
}

void main() {
  test('redactSensitive handles lists, nested maps, primitives, null', () {
    expect(redactSensitive(null), isNull);
    expect(redactSensitive(5), 5);
    final out = redactSensitive(<dynamic>[
      <String, dynamic>{
        'a': <dynamic>[
          <String, dynamic>{'RefreshToken': 'LEAK', 'x': 1},
        ],
      },
    ]).toString();
    expect(out, isNot(contains('LEAK')));
    expect(out, contains('x: 1'));
  });

  test('redacts new/reset password and verification fields', () {
    final out = redactSensitive(<String, dynamic>{
      'newPassword': 'LEAK1',
      'resetToken': 'LEAK2',
      'verificationToken': 'LEAK3',
      'Authorization': 'Bearer LEAK4',
    }).toString();
    expect(out, isNot(contains('LEAK')));
  });

  test('response bodies (list/nested) containing tokens are redacted',
      () async {
    final log = await _logOf(<String, dynamic>{}, <String, dynamic>{
      'data': <dynamic>[
        <String, dynamic>{'refreshToken': 'LEAK_RT'},
      ],
    });
    expect(log, isNot(contains('LEAK')));
  });

  test('error response bodies are redacted too', () async {
    final log = await _logOf(
        <String, dynamic>{}, <String, dynamic>{'devOtp': 'LEAK_OTP'},
        status: 400);
    expect(log, isNot(contains('LEAK')));
  });

  test('form-encoded request body does not leak the password', () async {
    final log = await _logOf(
      'username=a%40b.c&password=LEAK_PW&refreshToken=LEAK_RT',
      <String, dynamic>{},
      contentType: Headers.formUrlEncodedContentType,
    );
    expect(log, isNot(contains('LEAK')));
  });

  test('JSON-string request body does not leak the password', () async {
    final log = await _logOf('{"password":"LEAK_PW"}', <String, dynamic>{});
    expect(log, isNot(contains('LEAK')));
  });

  test('request headers: authorization masked regardless of case', () async {
    final lines = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter =
          FakeAdapter((o) async => jsonBody(<String, dynamic>{}, 200))
      ..interceptors.add(RedactingLogInterceptor(sink: lines.add));
    await dio.get<dynamic>('/p',
        options: Options(headers: <String, dynamic>{
          'AUTHORIZATION': 'Bearer LEAK',
        }));
    expect(lines.join(), isNot(contains('LEAK')));
  });
}
