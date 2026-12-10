import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/users/data/user_profile.dart';

import '../../support/page_harness.dart';

/// A server that wants the email confirmed before it creates an account.
class _Session extends AuthSessionController {
  final List<String?> proofs = <String?>[];

  @override
  Future<UserProfile?> build() async => null;

  @override
  Future<void> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String? verificationToken,
  }) async {
    proofs.add(verificationToken);
    if (verificationToken == null) {
      final options = RequestOptions(path: '/auth/register');
      throw DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
              requestOptions: options,
              statusCode: 400,
              data: <String, dynamic>{'message': 'Please verify your email address first'}));
    }
  }

  @override
  Future<String?> sendEmailCode(String email) async => '123456';

  @override
  Future<String?> confirmEmail({required String email, required String code}) async => 'proof-$code';
}

void main() {
  setUpAll(loadRoboto);

  testWidgets('sign-up asks for the emailed code and then creates the account', (tester) async {
    final session = _Session();
    await pumpAppPage(tester, '/register', const RegisterPage(),
        size: const Size(430, 1600),
        overrides: [authSessionControllerProvider.overrideWith(() => session)]);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Asha Rao');
    await tester.enterText(fields.at(1), 'asha@example.com');
    await tester.enterText(fields.at(3), 'Str0ng!Passw0rd');
    await tester.tap(find.text('Create Account'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Development OTP: 123456'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(4), '123456');
    await tester.ensureVisible(find.text('Verify & create account'));
    await tester.tap(find.text('Verify & create account'));
    await tester.pump();
    await tester.pump();

    expect(session.proofs, <String?>[null, 'proof-123456']);
  });
}
