import 'package:spenticals/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';

class _Repo extends FakeAuthRepository {
  int resetCalls = 0;

  @override
  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    resetCalls++;
  }
}

void main() {
  Future<_Repo> open(WidgetTester tester) async {
    final repo = _Repo()..devResetToken = 'tok-1';
    await pumpPage(tester, const ForgotPasswordPage(), repo);
    await tester.enterText(find.byType(TextField).first, 'ada@example.com');
    await tester.tap(find.text('Send Reset Code'));
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('Continue is disabled until a code is typed (step 2)', (tester) async {
    final repo = await open(tester);
    await tester.enterText(find.byType(TextField).at(1), '');
    await tester.pump();
    final button = tester.widget<TextButton>(find
        .ancestor(
            of: find.text('Continue'), matching: find.byType(TextButton))
        .first);
    expect(button.onPressed, isNull);
    expect(repo.resetCalls, 0);
  });

  testWidgets('72-byte and length rules apply to the new password',
      (tester) async {
    final repo = await open(tester);
    // step 2 (token, prefilled from the dev token) -> Continue -> step 3 (new password)
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(2), 'short');
    await tester.tap(find.text('Reset Password'));
    await tester.pumpAndSettle();
    expect(find.text('Password must be between 8 and 100 characters.'),
        findsOneWidget);

    await tester.enterText(find.byType(TextField).at(2), 'é' * 40); // 80 bytes
    await tester.tap(find.text('Reset Password'));
    await tester.pumpAndSettle();
    expect(find.textContaining('at most 72 bytes'), findsOneWidget);
    expect(repo.resetCalls, 0);

    await tester.enterText(find.byType(TextField).at(2), 'é' * 36); // 72 bytes
    await tester.tap(find.text('Reset Password'));
    await tester.pumpAndSettle();
    expect(repo.resetCalls, 1);
    expect(find.text('Password updated'), findsOneWidget);
  });
}
