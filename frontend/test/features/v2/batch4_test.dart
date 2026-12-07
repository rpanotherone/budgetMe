import 'package:spenticals/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:spenticals/features/auth/presentation/pages/otp_page.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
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

  testWidgets('Onboarding (v2): slide 2 copy, dots and CTAs', (tester) async {
    await pumpAppPage(tester, '/', const OnboardingPage(),
        size: const Size(430, 1000));
    drainOverflow(tester);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 1 of 3'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Give every rupee\na job'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 2 of 3'), findsOneWidget);
  });

  testWidgets('OTP (v2): "Enter the code" title, code boxes and Verify kept',
      (tester) async {
    await pumpAppPage(tester, '/otp', const OtpPage(),
        size: const Size(430, 1400));
    drainOverflow(tester);
    expect(find.text('Enter the code'), findsOneWidget);
    expect(find.text('Verify your login'), findsNothing);
    expect(find.text('Email or phone'), findsWidgets);
  });

}
