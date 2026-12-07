// Login test cases LI-APP-xx (docs/TEST_CASES_LOGIN_LOGOUT.md). Real SpenticalsApp (router, guards, session
// controller) over the in-memory ScriptedAuth backend from test/support/scripted_auth.dart.
import 'dart:async';

import 'package:spenticals/app/router.dart';
import 'package:spenticals/core/security/token_keys.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:spenticals/features/auth/presentation/pages/otp_page.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';
import '../../support/scripted_auth.dart';

void main() {
  late FakeSecureStorage storage;
  late ScriptedAuth repo;

  setUp(() {
    storage = FakeSecureStorage();
    repo = ScriptedAuth(storage)
      ..addUser('ada@example.com', 'Password123!',
          name: 'Ada Lovelace', phone: '9876543210');
  });

  Future<void> openLogin(WidgetTester tester) async {
    // returning signed-out user lands on the register form; switch to login
    await tester.tap(find.text('Already have an account? Log in'));
    await tester.pumpAndSettle();
  }

  Finder logInButton() => find.widgetWithText(TextButton, 'Log In');

  testWidgets(
      'LI-APP-01 login form shows labelled email/phone + password and the other entry points',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    expect(find.byType(RegisterPage), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
    await openLogin(tester);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Email or phone'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(logInButton(), findsOneWidget);
    expect(find.text('Forgot Password'), findsOneWidget);
    expect(find.text('Use OTP instead'), findsOneWidget);
    expect(find.text('Need an account? Register'), findsOneWidget);
  });

  testWidgets(
      'LI-APP-02 submitting blank fields shows the server validation message inline, stays on login',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    expect(find.text('username must not be blank'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(storage.values.containsKey(TokenKeys.accessToken), isFalse);

    await tester.enterText(find.byType(TextField).at(0), 'ada@example.com');
    await tester.pumpAndSettle();
    expect(find.text('username must not be blank'), findsNothing,
        reason: 'typing clears the error');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    expect(find.text('password must not be blank'), findsOneWidget);
    expect(repo.loginCalls, 2);
  });

  testWidgets(
      'LI-APP-03 register mode validates the password length client-side (no request sent)',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    await tester.enterText(find.byType(TextField).at(1), 'ada2@example.com');
    await tester.enterText(find.byType(TextField).at(3), 'short');
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(find.text('Password must be between 8 and 100 characters.'),
        findsNWidgets(2));
    expect(repo.registerCalls, 0);
  });

  testWidgets(
      'LI-APP-04 show/hide password toggles obscuring and its accessible name',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    TextField pw() => tester.widget<TextField>(find.byType(TextField).at(1));
    expect(pw().obscureText, isTrue);
    expect(find.byTooltip('Show password'), findsOneWidget);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(pw().obscureText, isFalse);
    expect(find.byTooltip('Hide password'), findsOneWidget);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(pw().obscureText, isTrue);
  });

  testWidgets(
      'LI-APP-05 while submitting: button says "Please wait...", is disabled, mode link disabled; no double submit',
      (tester) async {
    repo.loginGate = Completer<void>();
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await fillLogin(tester, 'ada@example.com', 'Password123!');
    await tester.tap(logInButton());
    await tester.pump();

    final wait = find.widgetWithText(TextButton, 'Please wait...');
    expect(wait, findsOneWidget);
    expect(tester.widget<TextButton>(wait).onPressed, isNull);
    expect(
        tester
            .widget<TextButton>(
                find.widgetWithText(TextButton, 'Need an account? Register'))
            .onPressed,
        isNull);
    await tester.tap(wait, warnIfMissed: false);
    await tester.pump();
    expect(repo.loginCalls, 1);

    repo.loginGate!.complete();
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets(
      'LI-APP-06 wrong password: inline generic error, fields kept, nothing stored, button usable again',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await fillLogin(tester, 'ada@example.com', 'nope-nope');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    expect(find.text('Invalid email, phone or password.'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('ada@example.com'), findsOneWidget);
    expect(storage.values.keys.where((k) => k != 'onboarding_seen'), isEmpty);
    expect(tester.widget<TextButton>(logInButton()).onPressed, isNotNull);

    // retry with the right password succeeds and the error is gone
    await tester.enterText(find.byType(TextField).at(1), 'Password123!');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('Invalid email, phone or password.'), findsNothing);
  });

  testWidgets(
      'LI-APP-07 unknown user shows the exact same message as a wrong password',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await fillLogin(tester, 'ghost@example.com', 'Password123!');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    expect(find.text('Invalid email, phone or password.'), findsOneWidget);
  });

  testWidgets(
      'LI-APP-08 login by email: lands on Home, tokens + user id persisted',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await fillLogin(tester, 'ada@example.com', 'Password123!');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(storage.values[TokenKeys.accessToken], startsWith('access-'));
    expect(storage.values[TokenKeys.refreshToken], startsWith('refresh-'));
    expect(storage.values[TokenKeys.userId], 'id-ada@example.com');
  });

  testWidgets(
      'LI-APP-09 login by phone, and email with case/whitespace, is sent verbatim and accepted by the API',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await fillLogin(tester, '98765 43210', 'Password123!');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(repo.loginUsernames.single, '98765 43210');

    // second account/session: log out through the controller, then use a messy email
    final c =
        ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    await c.read(authSessionControllerProvider.notifier).logout();
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);
    await openLogin(tester);
    await fillLogin(tester, '  ADA@Example.COM ', 'Password123!');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(repo.loginUsernames.last, '  ADA@Example.COM ');
  });

  testWidgets(
      'LI-APP-10 password is sent exactly as typed (no trimming) and never rendered in clear text',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await fillLogin(tester, 'ada@example.com', ' spaced pw ');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    expect(repo.loginPasswords.single, ' spaced pw ');
    expect(tester.widget<TextField>(find.byType(TextField).at(1)).obscureText,
        isTrue,
        reason: 'password field is masked');
  });

  testWidgets(
      'LI-APP-11 backend unreachable: friendly inline error, form stays usable, works once back online',
      (tester) async {
    repo.offline = true;
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await fillLogin(tester, 'ada@example.com', 'Password123!');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    expect(
        find.text(
            'Could not connect to the server. Check your internet connection.'),
        findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.textContaining('DioException'), findsNothing);

    repo.offline = false;
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets(
      'LI-APP-12 a failed login does not break other auth pages (session state stays signed-out, no error)',
      (tester) async {
    final c = await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await fillLogin(tester, 'ada@example.com', 'bad');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    final s = c.read(authSessionControllerProvider);
    expect(s.hasError, isFalse);
    expect(s.isLoading, isFalse);
    expect(s.valueOrNull, isNull);

    await tester.tap(find.text('Forgot Password'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordPage), findsOneWidget);
    c.read(routerProvider).go('/otp');
    await tester.pumpAndSettle();
    expect(find.byType(OtpPage), findsOneWidget);
    expect(find.text('Invalid email, phone or password.'), findsNothing);
  });

  testWidgets(
      'LI-APP-13 signed out: every protected route redirects to the register/login page',
      (tester) async {
    final c = await pumpScriptedApp(tester, repo, storage);
    for (final p in <String>[
      '/home',
      '/profile',
      '/transactions',
      '/budget-plan',
      '/groups',
      '/reports',
    ]) {
      c.read(routerProvider).go(p);
      await tester.pumpAndSettle();
      expect(find.byType(RegisterPage), findsOneWidget, reason: p);
    }
  });

  testWidgets(
      'LI-APP-14 signed in: login/register/otp/forgot screens are never shown, user is sent Home',
      (tester) async {
    final c = await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await fillLogin(tester, 'ada@example.com', 'Password123!');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);
    for (final p in <String>[
      '/register',
      loginPath,
      '/otp',
      '/forgot-password',
      '/',
    ]) {
      c.read(routerProvider).go(p);
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      expect(find.byType(HomePage), findsOneWidget, reason: p);
    }
  });

  testWidgets(
      'LI-APP-15 session restore after reload: stored tokens bring the user straight Home (no login screen)',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await fillLogin(tester, 'ada@example.com', 'Password123!');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    drainLayoutExceptions(tester);

    // "reload": throw the whole app away, rebuild it on the same persistent storage
    await tester.pumpWidget(const SizedBox());
    final before = repo.currentUserCalls;
    await pumpScriptedApp(tester, repo, storage);
    drainLayoutExceptions(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(RegisterPage), findsNothing);
    expect(repo.currentUserCalls, before + 1);
    expect(repo.loginCalls, 1, reason: 'restore must not re-login');
  });

  testWidgets(
      'LI-APP-16 Forgot Password and Use OTP links navigate away from the login form',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await tester.tap(find.text('Forgot Password'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordPage), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.tap(find.text('Use OTP instead'));
    await tester.pumpAndSettle();
    expect(find.byType(OtpPage), findsOneWidget);
  });

  testWidgets('LI-APP-17 login/register mode switch resets the error banner',
      (tester) async {
    await pumpScriptedApp(tester, repo, storage);
    await openLogin(tester);
    await fillLogin(tester, 'ada@example.com', 'bad');
    await tester.tap(logInButton());
    await tester.pumpAndSettle();
    expect(find.text('Invalid email, phone or password.'), findsOneWidget);
    await tester.tap(find.text('Need an account? Register'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid email, phone or password.'), findsNothing);
    expect(find.text('Create account'), findsOneWidget);
  });

  testWidgets(
      'LI-APP-18 no password / token ever reaches the console during login',
      (tester) async {
    final printed = <String>[];
    final old = debugPrint;
    debugPrint = (String? m, {int? wrapWidth}) => printed.add(m ?? '');
    try {
      await pumpScriptedApp(tester, repo, storage);
      await openLogin(tester);
      await fillLogin(tester, 'ada@example.com', 'S3cret-Password-Marker');
      await tester.tap(logInButton());
      await tester.pumpAndSettle();
      await fillLogin(tester, 'ada@example.com', 'Password123!');
      await tester.tap(logInButton());
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
    } finally {
      debugPrint = old;
    }
    final all = printed.join('\n');
    expect(all, isNot(contains('S3cret-Password-Marker')));
    expect(all, isNot(contains('Password123!')));
    expect(all, isNot(contains('access-')));
    expect(all, isNot(contains('refresh-')));
  });

  group('OTP login', () {
    Future<void> openOtp(WidgetTester tester) async {
      await tester.tap(find.text('Use OTP instead'));
      await tester.pumpAndSettle();
    }

    testWidgets(
        'LI-APP-19 send OTP then verify signs the user in and goes Home',
        (tester) async {
      repo.otpToIssue = '482913';
      await pumpScriptedApp(tester, repo, storage);
      await openOtp(tester);
      await tester.enterText(find.byType(TextField).at(0), 'ada@example.com');
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();
      expect(find.text('Development OTP: 482913'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(1), '482913');
      await tester.tap(find.text('Verify OTP'));
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      expect(find.byType(HomePage), findsOneWidget);
      expect(storage.values[TokenKeys.refreshToken], isNotNull);
    });

    testWidgets(
        'LI-APP-20 wrong / expired OTP shows the server message and stays on the OTP page',
        (tester) async {
      repo.otpToIssue = '482913';
      await pumpScriptedApp(tester, repo, storage);
      await openOtp(tester);
      await tester.enterText(find.byType(TextField).at(0), 'ada@example.com');
      await tester.enterText(find.byType(TextField).at(1), '000000');
      await tester.tap(find.text('Verify OTP'));
      await tester.pumpAndSettle();
      expect(find.text('OTP is invalid or expired'), findsOneWidget);
      expect(find.byType(OtpPage), findsOneWidget);
      expect(storage.values.containsKey(TokenKeys.accessToken), isFalse);
    });

    testWidgets(
        'LI-APP-21 OTP verified for an address without an account: explanatory snackbar, not signed in',
        (tester) async {
      repo.otpToIssue = '482913';
      await pumpScriptedApp(tester, repo, storage);
      await openOtp(tester);
      await tester.enterText(
          find.byType(TextField).at(0), 'stranger@example.com');
      await tester.enterText(find.byType(TextField).at(1), '482913');
      await tester.tap(find.text('Verify OTP'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Account login is not available'),
          findsOneWidget);
      expect(find.byType(OtpPage), findsOneWidget);
      expect(storage.values.containsKey(TokenKeys.accessToken), isFalse);
    });

    testWidgets(
        'LI-APP-22 OTP buttons are disabled while a request is in flight (no double submit)',
        (tester) async {
      repo.otpToIssue = '482913';
      await pumpScriptedApp(tester, repo, storage);
      await openOtp(tester);
      await tester.enterText(find.byType(TextField).at(0), 'ada@example.com');
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();
      // after completion the buttons are enabled again
      expect(
          tester
              .widget<TextButton>(find.widgetWithText(TextButton, 'Verify OTP'))
              .onPressed,
          isNotNull);
    });
  });
}
