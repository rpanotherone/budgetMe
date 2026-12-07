import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';

void main() {
  late FakeAuthRepository repo;
  setUp(() => repo = FakeAuthRepository());

  testWidgets('renders register mode by default', (tester) async {
    await pumpPage(tester, const RegisterPage(), repo);
    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Full name'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Password strength'), findsOneWidget);
  });

  testWidgets('short password shows inline error, no repository call',
      (tester) async {
    await pumpPage(tester, const RegisterPage(), repo);
    await tester.enterText(find.byType(TextField).at(3), 'short');
    await tester.pump();
    expect(find.text('Too short'), findsOneWidget);
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(find.text('Password must be between 8 and 100 characters.'),
        findsNWidgets(2));
    expect(repo.registerCalls, 0);
  });

  testWidgets('valid password reaches the repository', (tester) async {
    await pumpPage(tester, const RegisterPage(), repo);
    await tester.enterText(find.byType(TextField).at(0), 'Ada Lovelace');
    await tester.enterText(find.byType(TextField).at(1), 'ada@example.com');
    await tester.enterText(find.byType(TextField).at(3), 'Str0ng!Passw0rd');
    await tester.pump();
    expect(find.text('Strong'), findsOneWidget);
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(repo.registerCalls, 1);
  });

  testWidgets('password visibility toggle works', (tester) async {
    await pumpPage(tester, const RegisterPage(), repo);
    bool obscured() => tester
        .widget<EditableText>(find.byType(EditableText).at(3))
        .obscureText;
    expect(obscured(), isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(obscured(), isFalse);
    expect(find.byTooltip('Hide password'), findsOneWidget);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(obscured(), isTrue);
  });

  testWidgets('login mode toggle hides register-only UI and skips length check',
      (tester) async {
    await pumpPage(tester, const RegisterPage(), repo);
    await tester.tap(find.text('Already have an account? Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Full name'), findsNothing);
    expect(find.text('Password strength'), findsNothing);
    expect(find.text('Forgot Password'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'ada@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'abc');
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    expect(repo.loginCalls, 1);
    expect(find.text('Password must be between 8 and 100 characters.'),
        findsNothing);

    await tester.tap(find.text('Need an account? Register'));
    await tester.pumpAndSettle();
    expect(find.text('Create account'), findsOneWidget);
  });
}
