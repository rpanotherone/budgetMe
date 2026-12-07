import 'dart:async';

import 'package:spenticals/core/validation/validators.dart';
import 'package:spenticals/core/widgets/feedback/bm_rate_limit.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';
import 'otp_resend_cooldown_test.dart' show tooMany;

/// BE-042 login lockout (HTTP 429 + Retry-After) and the client validation added with it.
void main() {
  late FakeAuthRepository repo;
  setUp(() => repo = FakeAuthRepository());

  Future<void> openLogin(WidgetTester tester) async {
    await pumpPage(tester, const RegisterPage(startInLoginMode: true), repo);
    await tester.enterText(find.byType(TextField).at(0), 'ada@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'wrong-password');
  }

  testWidgets(
      '429 shows the amber banner and a disabled countdown, keeps input',
      (tester) async {
    final handle = tester.ensureSemantics();
    repo.loginError = tooMany(
      retryAfter: '872',
      message: 'Too many failed login attempts. Try again in 15 minutes.',
    );
    await openLogin(tester);
    await tester.tap(find.text('Log In'));
    await tester.pump();
    await tester.pump();

    expect(repo.loginCalls, 1);
    expect(
        find.text('Too many failed login attempts.'),
        findsOneWidget);
    expect(find.text('Try again in 15 minutes.'), findsOneWidget);
    expect(find.text('Try again in 14:32'), findsOneWidget);
    expect(find.text('Log In'), findsNothing);
    // never an "offline" state, never a raw error banner
    expect(find.textContaining("Can't reach the server"), findsNothing);
    // typed identifier kept
    expect(find.text('ada@example.com'), findsOneWidget);
    // screen reader: spoken per minute, not per second
    expect(find.bySemanticsLabel('Log in. Try again in 15 minutes'),
        findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Try again in 14:30'), findsOneWidget);
    expect(find.bySemanticsLabel('Log in. Try again in 15 minutes'),
        findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    handle.dispose();
  });

  testWidgets('the countdown re-enables Log In at zero', (tester) async {
    repo.loginError = tooMany(retryAfter: '3', message: 'Locked');
    await openLogin(tester);
    await tester.tap(find.text('Log In'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Try again in 0:03'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Locked'), findsNothing);
    // and a retry goes to the server again
    await tester.tap(find.text('Log In'));
    await tester.pump();
    await tester.pump();
    expect(repo.loginCalls, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('FE-064: Retry-After 891 starts at 14:51, banner says 15 minutes',
      (tester) async {
    repo.loginError = tooMany(retryAfter: '891', message: 'Locked');
    await openLogin(tester);
    await tester.tap(find.text('Log In'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Try again in 14:51'), findsOneWidget);
    expect(find.text('Too many failed login attempts.'), findsOneWidget);
    expect(find.text('Try again in 15 minutes.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('missing Retry-After falls back to 15 minutes', (tester) async {
    repo.loginError = tooMany(message: 'Locked');
    await openLogin(tester);
    await tester.tap(find.text('Log In'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Try again in 15:00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('double tap submits once', (tester) async {
    repo.loginGate = Completer<void>();
    await openLogin(tester);
    await tester.tap(find.text('Log In'));
    await tester.pump();
    await tester.testTextInput
        .receiveAction(TextInputAction.done); // Enter while sending
    await tester.pump();
    expect(find.text('Please wait...'), findsOneWidget);
    repo.loginGate!.complete();
    await tester.pumpAndSettle();
    expect(repo.loginCalls, 1);
  });

  testWidgets('a normal login failure is not a lockout', (tester) async {
    await openLogin(tester);
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Try again in'), findsNothing);
    expect(find.text('Log In'), findsOneWidget);
  });

  testWidgets('Enter in the password field submits the login (FE-056)',
      (tester) async {
    await openLogin(tester);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(repo.loginCalls, 1);
  });

  group('shared helpers', () {
    test('rateLimitWaitSeconds: header, fallback, cap', () {
      expect(rateLimitWaitSeconds(tooMany(retryAfter: '45')), 45);
      expect(rateLimitWaitSeconds(tooMany(), fallback: 30), 30);
      expect(rateLimitWaitSeconds(tooMany(retryAfter: '0')), 1);
      expect(rateLimitWaitSeconds(tooMany(retryAfter: '9999999')), 3600);
      expect(rateLimitWaitSeconds(Exception('x'), fallback: 7), 7);
    });
    test('formatMmSs and spokenWait', () {
      expect(formatMmSs(0), '0:00');
      expect(formatMmSs(9), '0:09');
      expect(formatMmSs(872), '14:32');
      expect(formatMmSs(3600), '60:00');
      expect(spokenWait(872), '15 minutes');
      expect(spokenWait(60), '1 minute');
      expect(spokenWait(59, step: 60), '59 seconds');
      expect(spokenWait(29, step: 10), '30 seconds');
    });
  });

  group('validators (FE-048, FE-057, password bytes, names)', () {
    test('email', () {
      expect(validateEmail('ada@example.com'), isNull);
      expect(validateEmail(' ada+tag@sub.example.co.in '), isNull);
      for (final bad in <String>[
        '',
        'ada',
        'ada@',
        '@x.com',
        'a b@x.com',
        'ada@x',
        'ada@@x.com'
      ]) {
        expect(validateEmail(bad), isNotNull, reason: bad);
      }
      expect(validateEmail('ada'), emailError);
    });

    test('phone: separators stripped, + and 8-15 digits, 10-digit 6-9 -> +91',
        () {
      expect(normalizePhone('+91 98765-43210'), '+919876543210');
      expect(normalizePhone('(+44) 20 7946 0958'), '+442079460958');
      expect(normalizePhone('9876543210'), '+919876543210');
      expect(normalizePhone('98765 43210'), '+919876543210');
      expect(
          normalizePhone('5876543210'), isNull); // 10 digits not starting 6-9
      expect(normalizePhone('+1234567'), isNull); // 7 digits
      expect(normalizePhone('+1234567890123456'), isNull); // 16 digits
      expect(normalizePhone('12345678'), isNull); // no plus
      expect(normalizePhone('abc'), isNull);
      expect(validatePhoneOptional(''), isNull);
      expect(validatePhoneOptional('   '), isNull);
      expect(validatePhoneOptional('12'), phoneError);
      expect(
          phoneError, 'Enter a valid phone number, for example +919876543210.');
    });

    test('password: 8-100 characters and at most 72 UTF-8 bytes', () {
      expect(validateNewPassword('Str0ng!Passw0rd'), isNull);
      expect(validateNewPassword('short'), passwordLengthError);
      expect(validateNewPassword('a' * 72), isNull);
      expect(validateNewPassword('a' * 73), passwordBytesError);
      expect(validateNewPassword('a' * 101), passwordLengthError);
      // 36 two-byte letters = 72 bytes ok, 37 = 74 bytes too long
      expect(validateNewPassword('é' * 36), isNull);
      expect(validateNewPassword('é' * 37), passwordBytesError);
      // emoji are 4 bytes: 18 = 72, 19 = 76
      expect(validateNewPassword('😀' * 18), isNull);
      expect(validateNewPassword('😀' * 19), passwordBytesError);
      expect(passwordByteLength('é😀a'), 2 + 4 + 1);
    });

    test('names: Unicode-aware, no control/invisible characters', () {
      for (final ok in <String>[
        'Rahul',
        'राहुल शर्मा',
        "O'Brien-Smith",
        '  Ann  ',
        'வணக்கம்',
        '😀'
      ]) {
        expect(validateFullName(ok), isNull, reason: ok);
      }
      for (final bad in <String>[
        '',
        '   ',
        ' ',
        ' ',
        '　',
        '​',
        '﻿',
        ' ​ ',
        'A\u0000B',
        'A\nB'
      ]) {
        expect(validateFullName(bad), isNotNull,
            reason: bad.codeUnits.toString());
      }
      expect(validateFullName('x' * 100), isNull);
      expect(
          validateFullName('x' * 101), 'Name must be at most 100 characters.');
    });
  });
}
