import 'package:budgetme/core/network/redacting_log_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_adapter.dart';

void main() {
  test('redactSensitive masks sensitive keys deeply, case-insensitively', () {
    final out = redactSensitive(<String, dynamic>{
      'username': 'a@b.c',
      'password': 'secret',
      'data': <String, dynamic>{
        'accessToken': 'LEAK_AT',
        'refreshToken': 'LEAK_RT',
        'devOtp': 'LEAK_OTP',
        'OTP': 'LEAK_OTP2',
        'devResetToken': 'LEAK_RESET',
        'list': <dynamic>[
          <String, dynamic>{'token': 'LEAK_T', 'ok': 1},
        ],
      },
    })! as Map<String, Object?>;
    final text = out.toString();
    expect(text, isNot(contains('LEAK')));
    expect(text, isNot(contains('secret')));
    expect(out['username'], 'a@b.c');
    expect(
        (out['data']! as Map<String, Object?>)['accessToken'], redactedValue);
  });

  test('interceptor logs never contain bearer token or body secrets', () async {
    final lines = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = FakeAdapter(
        (o) async => jsonBody(<String, dynamic>{
          'data': <String, dynamic>{'accessToken': 'LEAK_AT'},
        }, 200),
      )
      ..interceptors.add(RedactingLogInterceptor(sink: lines.add));
    await dio.post<dynamic>(
      '/p',
      data: <String, dynamic>{'password': 'LEAK_PW'},
      options: Options(headers: <String, dynamic>{
        'Authorization': 'Bearer LEAK_BEARER',
      }),
    );
    final all = lines.join('\n');
    expect(all, isNot(contains('LEAK')));
    expect(all, contains(redactedValue));
  });
}
