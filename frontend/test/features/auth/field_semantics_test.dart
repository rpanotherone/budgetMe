import 'package:budgetme/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:budgetme/features/auth/presentation/pages/otp_page.dart';
import 'package:budgetme/features/auth/presentation/pages/register_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';

/// Every text field on the auth forms must expose its visible label (not just the hint text) as its accessible name.
void main() {
  late FakeAuthRepository repo;
  setUp(() => repo = FakeAuthRepository());

  void expectLabelled(WidgetTester tester, List<String> labels) {
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(labels.length));
    for (var i = 0; i < labels.length; i++) {
      expect(tester.getSemantics(fields.at(i)).label, contains(labels[i]),
          reason: 'field #$i should be named "${labels[i]}"');
    }
  }

  testWidgets('register form', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPage(tester, const RegisterPage(), repo);
    expectLabelled(
        tester, ['Full name', 'Email address', 'Phone number', 'Password']);
    handle.dispose();
  });

  testWidgets('login form', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPage(tester, const RegisterPage(), repo);
    await tester.tap(find.text('Already have an account? Log in'));
    await tester.pumpAndSettle();
    expectLabelled(tester, ['Email or phone', 'Password']);
    handle.dispose();
  });

  testWidgets('forgot-password form', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPage(tester, const ForgotPasswordPage(), repo);
    expectLabelled(tester, ['Email or phone']);
    handle.dispose();
  });

  testWidgets('otp form', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPage(tester, const OtpPage(), repo);
    expectLabelled(tester, ['Email or phone', 'Verification code']);
    handle.dispose();
  });
}
