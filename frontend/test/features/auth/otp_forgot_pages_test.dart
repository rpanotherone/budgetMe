import 'package:spenticals/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:spenticals/features/auth/presentation/pages/otp_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';

void main() {
  late FakeAuthRepository repo;
  setUp(() => repo = FakeAuthRepository());

  group('OtpPage', () {
    testWidgets('neutral message when no dev OTP is returned', (tester) async {
      await pumpPage(tester, const OtpPage(), repo);
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();
      expect(repo.otpCalls, 1);
      expect(
        find.text('If the account exists, a code was sent. Enter it above.'),
        findsOneWidget,
      );
      expect(find.textContaining('Development OTP'), findsNothing);
      expect(find.text('OTP expires in 5 minutes'), findsOneWidget);
    });

    testWidgets('dev OTP card when a dev code is present', (tester) async {
      repo.devOtp = '123456';
      await pumpPage(tester, const OtpPage(), repo);
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();
      expect(find.text('Development OTP: 123456'), findsOneWidget);
      expect(find.textContaining('If the account exists'), findsNothing);
    });
  });

  group('ForgotPasswordPage', () {
    testWidgets('neutral message when no dev reset code', (tester) async {
      await pumpPage(tester, const ForgotPasswordPage(), repo);
      expect(find.text('Reset Password'), findsNothing);
      await tester.tap(find.text('Send Reset Code'));
      await tester.pumpAndSettle();
      expect(repo.forgotCalls, 1);
      expect(
        find.text(
            'If an account exists for this email, a 6-digit code was sent. It expires in 10 minutes.'),
        findsOneWidget,
      );
      expect(find.textContaining('Development reset code'), findsNothing);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('Reset Password'), findsNothing);
      expect(find.text('Send Reset Code'), findsNothing);
    });

    testWidgets('dev reset token card when present', (tester) async {
      repo.devResetToken = 'tok-abc';
      await pumpPage(tester, const ForgotPasswordPage(), repo);
      await tester.tap(find.text('Send Reset Code'));
      await tester.pumpAndSettle();
      expect(find.text('Development reset code: tok-abc'), findsOneWidget);
      expect(find.textContaining('If the account exists'), findsNothing);
    });
  });
}
