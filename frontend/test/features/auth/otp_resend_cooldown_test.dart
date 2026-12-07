import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/features/auth/presentation/pages/otp_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';

DioException tooMany({
  String? retryAfter,
  String message = 'Please wait 12 seconds before requesting another code',
}) {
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
        'data': null,
      },
    ),
  );
}

TextButton _button(WidgetTester tester, String text) =>
    tester.widget<TextButton>(find
        .ancestor(of: find.text(text), matching: find.byType(TextButton))
        .first);

void main() {
  late FakeAuthRepository repo;
  setUp(() => repo = FakeAuthRepository());

  group('retryAfterSeconds', () {
    test('parses delta seconds on 429 only', () {
      expect(retryAfterSeconds(tooMany(retryAfter: '17')), 17);
      expect(retryAfterSeconds(tooMany(retryAfter: ' 5 ')), 5);
      expect(retryAfterSeconds(tooMany(retryAfter: '0')), 1);
      expect(retryAfterSeconds(tooMany(retryAfter: '-3')), 1);
      expect(retryAfterSeconds(tooMany(retryAfter: 'soon')), isNull);
      expect(retryAfterSeconds(tooMany()), isNull);
      expect(retryAfterSeconds(Exception('x')), isNull);
      expect(isTooManyRequests(tooMany()), isTrue);
      expect(isTooManyRequests(Exception('x')), isFalse);
    });
  });

  testWidgets('successful send starts a visible 30 s resend countdown',
      (tester) async {
    await pumpPage(tester, const OtpPage(), repo);
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    await tester.pump();
    expect(repo.otpCalls, 1);
    expect(find.text('Resend code in 0:30'), findsOneWidget);
    expect(_button(tester, 'Send OTP').onPressed, isNull);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Resend code in 0:29'), findsOneWidget);

    await tester.pump(const Duration(seconds: 29));
    expect(find.text('Did not receive it? Resend'), findsOneWidget);
    expect(_button(tester, 'Did not receive it? Resend').onPressed, isNotNull);

    await tester.tap(find.text('Did not receive it? Resend'));
    await tester.pump();
    await tester.pump();
    expect(repo.otpCalls, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('429 uses Retry-After, shows the server message, blocks until 0',
      (tester) async {
    final handle = tester.ensureSemantics();
    repo.otpError = tooMany(retryAfter: '12');
    await pumpPage(tester, const OtpPage(), repo);
    await tester.enterText(find.byType(TextField).first, 'a@b.co');
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Please wait 12 seconds before requesting another code'),
        findsOneWidget);
    expect(find.text('Try again in 0:12'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing); // no raw error toast
    // typed destination is kept; the banner is announced; the countdown button is a disabled button
    expect(find.text('a@b.co'), findsOneWidget);
    expect(
        find.bySemanticsLabel(
            'Please wait 12 seconds before requesting another code'),
        findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Send OTP\. Try again in')),
        findsOneWidget);

    await tester.tap(find.text('Try again in 0:12'), warnIfMissed: false);
    await tester.pump();
    expect(repo.otpCalls, 1); // no extra call

    await tester.pump(const Duration(seconds: 11));
    expect(find.text('Try again in 0:01'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Send OTP'), findsOneWidget);
    expect(find.text('Please wait 12 seconds before requesting another code'),
        findsNothing);
    expect(_button(tester, 'Send OTP').onPressed, isNotNull);
    await tester.pumpWidget(const SizedBox());
    handle.dispose();
  });

  testWidgets('429 without Retry-After falls back to 30 s', (tester) async {
    repo.otpError = tooMany(message: 'Slow down');
    await pumpPage(tester, const OtpPage(), repo);
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Slow down'), findsOneWidget);
    expect(find.text('Try again in 0:30'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a huge Retry-After is capped at one hour', (tester) async {
    repo.otpError = tooMany(retryAfter: '99999999');
    await pumpPage(tester, const OtpPage(), repo);
    await tester.tap(find.text('Send OTP'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Try again in 60:00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('double tap on Send OTP sends once', (tester) async {
    await pumpPage(tester, const OtpPage(), repo);
    await tester.tap(find.text('Send OTP'));
    await tester.tap(find.text('Send OTP'), warnIfMissed: false);
    await tester.pump();
    await tester.pump();
    expect(repo.otpCalls, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('other errors keep the normal message and start no countdown',
      (tester) async {
    repo.otpError = DioException(requestOptions: RequestOptions(path: '/x'));
    await pumpPage(tester, const OtpPage(), repo);
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Send OTP'), findsOneWidget);
    expect(find.textContaining('Try again in'), findsNothing);
    expect(find.textContaining('Resend code in'), findsNothing);
  });

  group('OTP boxes input', () {
    testWidgets(
        'typing fills the boxes; paste keeps digits only; Verify needs 6',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPage(tester, const OtpPage(), repo);
      expect(find.bySemanticsLabel('Digit 1 of 6'), findsOneWidget);
      expect(find.bySemanticsLabel('Digit 6 of 6'), findsOneWidget);
      TextButton verify() => _button(tester, 'Verify OTP');
      // looks disabled (dimmed) until 6 digits; tapping an incomplete code does nothing
      expect(
          find
              .ancestor(
                  of: find.text('Verify OTP'), matching: find.byType(Opacity))
              .first,
          findsOneWidget);
      await tester.tap(find.text('Verify OTP'));
      await tester.pump();
      expect(repo.otpCalls, 0);

      final otpField = find.byType(TextField).last;
      await tester.enterText(otpField, '12');
      await tester.pump();

      // paste "123 456" / dashes: non-digits dropped
      await tester.enterText(otpField, '123 456');
      await tester.pump();
      expect(tester.widget<TextField>(otpField).controller!.text, '123456');
      expect(verify().onPressed, isNotNull);
      expect(
          tester
              .widget<Opacity>(find
                  .ancestor(
                      of: find.text('Verify OTP'),
                      matching: find.byType(Opacity))
                  .first)
              .opacity,
          1);

      // extra digits are ignored
      await tester.enterText(otpField, '1234567890');
      await tester.pump();
      expect(tester.widget<TextField>(otpField).controller!.text, '123456');
      handle.dispose();
    });
  });
}
