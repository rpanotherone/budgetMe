import 'package:budgetme/core/network/api_error_message.dart';
import 'package:budgetme/features/auth/presentation/pages/otp_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';

DioException _tooMany(
    {String? retryAfter,
    String message = 'Please wait 12 seconds before requesting another code'}) {
  final req = RequestOptions(path: '/api/v1/auth/otp/send');
  return DioException(
    requestOptions: req,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: req,
      statusCode: 429,
      headers: Headers.fromMap(<String, List<String>>{
        if (retryAfter != null) 'retry-after': <String>[retryAfter],
      }),
      data: <String, dynamic>{
        'success': false,
        'message': message,
        'data': null
      },
    ),
  );
}

TextButton _button(WidgetTester tester, String text) =>
    tester.widget<TextButton>(find
        .ancestor(
            of: find.textContaining(text), matching: find.byType(TextButton))
        .first);

void main() {
  late FakeAuthRepository repo;
  setUp(() => repo = FakeAuthRepository());

  group('retryAfterSeconds', () {
    test('parses delta seconds on 429 only', () {
      expect(retryAfterSeconds(_tooMany(retryAfter: '17')), 17);
      expect(retryAfterSeconds(_tooMany(retryAfter: ' 5 ')), 5);
      expect(retryAfterSeconds(_tooMany(retryAfter: '0')), 1);
      expect(retryAfterSeconds(_tooMany(retryAfter: '-3')), 1);
      expect(retryAfterSeconds(_tooMany(retryAfter: 'soon')), isNull);
      expect(retryAfterSeconds(_tooMany()), isNull);
      expect(retryAfterSeconds(Exception('x')), isNull);
      expect(isTooManyRequests(_tooMany()), isTrue);
      expect(isTooManyRequests(Exception('x')), isFalse);
    });
  });

  testWidgets('successful send starts a visible 30 s countdown',
      (tester) async {
    await pumpPage(tester, const OtpPage(), repo);
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    await tester.pump();
    expect(repo.otpCalls, 1);
    expect(find.text('Send OTP (wait 30s)'), findsOneWidget);
    expect(find.text('Resend available in 30s'), findsOneWidget);
    expect(_button(tester, 'Resend available').onPressed, isNull);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Resend available in 29s'), findsOneWidget);

    await tester.pump(const Duration(seconds: 29));
    expect(find.text('Send OTP'), findsOneWidget);
    expect(find.text('Did not receive it? Resend'), findsOneWidget);
    expect(_button(tester, 'Did not receive').onPressed, isNotNull);

    // allowed again
    await tester.tap(find.text('Did not receive it? Resend'));
    await tester.pump();
    await tester.pump();
    expect(repo.otpCalls, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      '429 uses Retry-After, shows the friendly server message, no resend until 0',
      (tester) async {
    final handle = tester.ensureSemantics();
    repo.otpError = _tooMany(retryAfter: '12');
    await pumpPage(tester, const OtpPage(), repo);
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Please wait 12 seconds before requesting another code'),
        findsOneWidget);
    expect(find.text('Resend available in 12s'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing); // no raw error toast
    // screen readers get the notice announced (live region)
    expect(
        find.bySemanticsLabel(
            'Please wait 12 seconds before requesting another code'),
        findsOneWidget);

    await tester.tap(find.textContaining('Resend available'),
        warnIfMissed: false);
    await tester.pump();
    expect(repo.otpCalls, 1); // disabled: no extra call

    await tester.pump(const Duration(seconds: 11));
    expect(find.text('Resend available in 1s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Did not receive it? Resend'), findsOneWidget);
    expect(find.text('Please wait 12 seconds before requesting another code'),
        findsNothing);
    await tester.pumpWidget(const SizedBox());
    handle.dispose();
  });

  testWidgets('429 without Retry-After falls back to 30 s', (tester) async {
    repo.otpError = _tooMany(message: 'Slow down');
    await pumpPage(tester, const OtpPage(), repo);
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Slow down'), findsOneWidget);
    expect(find.text('Resend available in 30s'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'other errors still show the normal message and do not start a countdown',
      (tester) async {
    repo.otpError = DioException(requestOptions: RequestOptions(path: '/x'));
    await pumpPage(tester, const OtpPage(), repo);
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Send OTP'), findsOneWidget);
    expect(find.textContaining('Resend available'), findsNothing);
  });
}
