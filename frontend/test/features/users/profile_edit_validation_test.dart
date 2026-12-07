import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

const _user = UserProfile(
  id: '1',
  email: 'ada@example.com',
  fullName: 'Ada Lovelace',
  phone: '+911234567890',
);

class _Session extends AuthSessionController {
  _Session({this.failWith});
  final Object? failWith;
  int saves = 0;

  @override
  Future<UserProfile?> build() async => _user;

  @override
  Future<void> updateProfile({
    String? fullName,
    String? phone,
    String? preferredCurrency,
    String? locale,
  }) async {
    saves++;
    if (failWith != null) throw failWith!;
  }
}

DioException _badRequest(String message) {
  final req = RequestOptions(path: '/api/v1/users/me');
  return DioException(
    requestOptions: req,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: req,
      statusCode: 400,
      data: <String, dynamic>{
        'success': false,
        'message': message,
        'data': null,
      },
    ),
  );
}

Future<_Session> _openDialog(WidgetTester tester, {Object? failWith}) async {
  final session = _Session(failWith: failWith);
  await pumpAppPage(tester, '/profile', const ProfilePage(),
      size: const Size(430, 1600),
      overrides: [authSessionControllerProvider.overrideWith(() => session)]);
  drainOverflow(tester);
  await tester.tap(find.text('Edit'));
  await tester.pumpAndSettle();
  return session;
}

void main() {
  setUpAll(loadRoboto);

  group('friendly server messages', () {
    test('field validation sentences', () {
      expect(apiErrorMessage(_badRequest('fullName must not be blank')),
          "Full name can't be blank.");
      expect(
          apiErrorMessage(_badRequest('phone size must be between 0 and 20')),
          'Phone number must be at most 20 characters.');
      expect(
          apiErrorMessage(
              _badRequest('fullName size must be between 0 and 100')),
          'Full name must be at most 100 characters.');
      expect(
          apiErrorMessage(
              _badRequest('password size must be between 8 and 100')),
          'Password must be between 8 and 100 characters.');
      expect(apiErrorMessage(_badRequest('Something unrelated')),
          'Something unrelated');
    });
  });

  testWidgets('blank name: inline error, dialog stays open, no server call',
      (tester) async {
    final session = await _openDialog(tester);
    await tester.enterText(find.byType(TextFormField).first, '   ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your full name.'), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(session.saves, 0);
  });

  testWidgets('over-long values are rejected client-side', (tester) async {
    final session = await _openDialog(tester);
    await tester.enterText(find.byType(TextFormField).first, 'x' * 101);
    await tester.enterText(find.byType(TextFormField).at(1), '1' * 21);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Name must be at most 100 characters.'), findsOneWidget);
    expect(find.text('Enter a valid phone number, for example +919876543210.'),
        findsOneWidget);
    expect(session.saves, 0);
  });

  testWidgets(
      'server rejection: friendly inline message, dialog open, input kept',
      (tester) async {
    final session = await _openDialog(tester,
        failWith: _badRequest('fullName must not be blank'));
    await tester.enterText(find.byType(TextFormField).first, 'Ada King');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(session.saves, 1);
    expect(find.text("Full name can't be blank."), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(
        find.text('Ada King'), findsOneWidget); // what the user typed is kept
    expect(find.byType(SnackBar), findsNothing);
    // can retry
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(session.saves, 2);
  });

  testWidgets('valid save closes the dialog', (tester) async {
    final session = await _openDialog(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Ada King');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(session.saves, 1);
    expect(find.text('Edit profile'), findsNothing);
  });
}
