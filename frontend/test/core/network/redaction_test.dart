import 'package:spenticals/core/network/redacting_log_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_adapter.dart';

void main() {
  _piiTests();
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
    expect(out['username'], redactedValue); // username/email are PII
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

void _piiTests() {
  test('masks PII fields at any depth, case-insensitively', () {
    final out = redactSensitive(<String, dynamic>{
      'Email': 'LEAK_EMAIL@x.com',
      'data': <String, dynamic>{
        'id': 'LEAK_ID',
        'userId': 'LEAK_UID',
        'fullName': 'LEAK_NAME',
        'phone': 'LEAK_PHONE',
        'Destination': 'LEAK_DEST',
        'profile': <dynamic>[
          <String, dynamic>{
            'name': 'LEAK_N2',
            'PhoneNumber': 'LEAK_P2',
            'currency': 'INR'
          },
        ],
      },
    }).toString();
    expect(out, isNot(contains('LEAK')));
    expect(out, contains('currency: INR'));
  });

  test('masks PII in JSON-string and form bodies', () {
    final out = redactSensitive(
      '{"email":"LEAK_E@x.com","fullName":"LEAK_FN"} phone=LEAK_PH&destination=LEAK_D',
    ).toString();
    expect(out, isNot(contains('LEAK')));
  });

  test('interceptor never logs the /users/me profile PII', () async {
    final lines = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://x'))
      ..httpClientAdapter = FakeAdapter(
        (o) async => jsonBody(<String, dynamic>{
          'data': <String, dynamic>{
            'id': 'LEAK_ID',
            'email': 'LEAK_E@x.com',
            'phone': 'LEAK_PH',
            'fullName': 'LEAK_FN',
            'preferredCurrency': 'INR',
          },
        }, 200),
      )
      ..interceptors.add(RedactingLogInterceptor(sink: lines.add));
    await dio.get<dynamic>('/users/me');
    final all = lines.join('\n');
    expect(all, isNot(contains('LEAK')));
    expect(all, contains('INR'));
  });
}
