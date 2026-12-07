import 'package:spenticals/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';

/// UX-THEME-6: three separate views (identify, token, new password) with Back keeping typed values.
class _Repo extends FakeAuthRepository {
  Object? forgotError;
  int verifyCalls = 0;

  @override
  Future<String> verifyResetCode({
    required String destination,
    required String code,
  }) {
    verifyCalls++;
    return super.verifyResetCode(destination: destination, code: code);
  }

  Object? resetError;

  @override
  Future<String?> forgotPassword(String destination) async {
    forgotCalls++;
    if (forgotError != null) throw forgotError!;
    return null;
  }

  @override
  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    if (resetError != null) throw resetError!;
  }
}

DioException _resp(int status, String message, {String? retryAfter}) {
  final req = RequestOptions(path: '/x');
  return DioException(
    requestOptions: req,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: req,
      statusCode: status,
      headers: Headers.fromMap(
          {if (retryAfter != null) 'retry-after': [retryAfter]}),
      data: {'success': false, 'message': message},
    ),
  );
}

void main() {
  Future<void> toStep2(WidgetTester tester, _Repo repo) async {
    await pumpPage(tester, const ForgotPasswordPage(), repo);
    await tester.enterText(find.byType(TextField).first, 'ada@example.com');
    await tester.tap(find.text('Send Reset Code'));
    await tester.pumpAndSettle();
  }

  bool continueEnabled(WidgetTester tester) => tester
      .widget<TextButton>(find
          .ancestor(
              of: find.text('Continue'), matching: find.byType(TextButton))
          .first)
      .onPressed != null;

  testWidgets('each step shows only its own controls', (tester) async {
    final repo = _Repo();
    await pumpPage(tester, const ForgotPasswordPage(), repo);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Send Reset Code'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'ada@example.com');
    await tester.tap(find.text('Send Reset Code'));
    await tester.pumpAndSettle();
    // step 2: token field + disabled Continue, no password field, no Send
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Send Reset Code'), findsNothing);
    expect(find.text('Reset Password'), findsNothing);
    expect(continueEnabled(tester), isFalse);
    await tester.enterText(find.byType(TextField).at(1), '482910');
    await tester.pump();
    await tester.pump();
    expect(continueEnabled(tester), isTrue);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    // step 3: password + strength + Reset Password
    expect(find.byType(TextField), findsNWidgets(3));
    expect(find.text('Password strength'), findsOneWidget);
    expect(find.text('Reset Password'), findsOneWidget);
    // v2: the sign-out consequence is stated before resetting.
    expect(find.text('You will be signed out on your other devices.'),
        findsOneWidget);
    expect(find.text('Continue'), findsNothing);
  });

  testWidgets('Back steps 3 -> 2 -> 1 keeping the typed values',
      (tester) async {
    final repo = _Repo();
    await toStep2(tester, repo);
    await tester.enterText(find.byType(TextField).at(1), '482910');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(2), 'Str0ng!Passw0rd');

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('482910'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Send Reset Code'), findsOneWidget);
    expect(find.text('ada@example.com'), findsOneWidget);

    // forward again: the password typed earlier is still there
    await tester.tap(find.text('Send Reset Code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Reset Password'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField).at(2)).controller!.text,
        'Str0ng!Passw0rd');
  });

  testWidgets('a wrong emailed code is rejected on step 2 and does not advance',
      (tester) async {
    final repo = _Repo()
      ..verifyResetError = _resp(400, 'Reset code is invalid or expired');
    await toStep2(tester, repo);
    await tester.enterText(find.byType(TextField).at(1), '000000');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Reset code is invalid or expired'), findsOneWidget); // on the code field
    expect(find.text('Reset Password'), findsNothing);
    expect(find.byType(TextField), findsNWidgets(2));
  });

  testWidgets('going back and forward does not re-verify the already spent code',
      (tester) async {
    final repo = _Repo();
    await toStep2(tester, repo);
    await tester.enterText(find.byType(TextField).at(1), '482910');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(repo.verifyCalls, 1);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(repo.verifyCalls, 1); // the code is single use: the cached reset token is reused
    expect(find.text('Reset Password'), findsOneWidget);
  });

  testWidgets('invalid or expired token shows inline on step 3 and a banner',
      (tester) async {
    final repo = _Repo()
      ..resetError = _resp(400, 'Reset token is invalid or has expired.');
    await toStep2(tester, repo);
    await tester.enterText(find.byType(TextField).at(1), '482910');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(2), 'Str0ng!Passw0rd');
    await tester.tap(find.text('Reset Password'));
    await tester.pumpAndSettle();
    expect(find.text('Reset token is invalid or has expired.'),
        findsNWidgets(2));
    expect(find.text('Password updated'), findsNothing);
  });

  testWidgets('429 on step 1: amber banner and disabled countdown',
      (tester) async {
    final repo = _Repo()
      ..forgotError = _resp(429, 'Too many reset requests.', retryAfter: '872');
    await pumpPage(tester, const ForgotPasswordPage(), repo);
    await tester.enterText(find.byType(TextField).first, 'ada@example.com');
    await tester.tap(find.text('Send Reset Code'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Too many reset requests.'), findsOneWidget);
    expect(find.text('Try again in 15 minutes.'), findsOneWidget);
    expect(find.text('Try again in 14:32'), findsOneWidget);
    expect(find.text('Send Reset Code'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
