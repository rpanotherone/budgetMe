import 'package:budgetme/features/auth/presentation/pages/register_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  testWidgets('Login (v2): "or" divider and trust footer, existing actions kept',
      (tester) async {
    await pumpAppPage(tester, '/register',
        const RegisterPage(startInLoginMode: true),
        size: const Size(430, 1400));
    drainOverflow(tester);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign in to see your budget.'), findsOneWidget);
    expect(find.text('or'), findsOneWidget);
    expect(find.text('Your data is encrypted and never sold.'), findsOneWidget);
    expect(find.text('Use OTP instead'), findsOneWidget);
    expect(find.text('Forgot Password'), findsOneWidget);
  });
}
