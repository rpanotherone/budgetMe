import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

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

Future<void> _pump(WidgetTester tester, _Repo repo, String initial) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: initial,
    routes: <RouteBase>[
      GoRoute(
        path: '/register',
        builder: (_, state) => RegisterPage(
          startInLoginMode: state.uri.queryParameters['mode'] == 'login' ||
              state.extra == registerLoginExtra,
        ),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (_, __) => const ForgotPasswordPage(),
      ),
      GoRoute(path: '/profile', builder: (_, __) => const ProfilePage()),
    ],
  );
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(repo),
      secureStorageProvider.overrideWithValue(FakeSecureStorage()),
      authSessionControllerProvider.overrideWith(() => _SignedOut()),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('successful password reset lands on the LOGIN form',
      (tester) async {
    final repo = _Repo()..devResetToken = 'tok-1';
    await _pump(tester, repo, '/forgot-password');
    await tester.enterText(find.byType(TextField).first, 'ada@example.com');
    await tester.tap(find.text('Send Reset Code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'tok-1');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(2), 'NewPassword456!');
    await tester.tap(find.text('Reset Password'));
    await tester.pumpAndSettle();

    expect(repo.resetCalls, 1);
    // success state, then Back to Login opens the LOGIN form
    expect(find.text('Password updated'), findsOneWidget);
    expect(find.text("You've been signed out on your other devices."),
        findsOneWidget);
    await tester.tap(find.text('Back to Login'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Create account'), findsNothing);
  });

  testWidgets('Back to Login from forgot-password opens login mode',
      (tester) async {
    await _pump(tester, _Repo(), '/forgot-password');
    await tester.tap(find.text('Back to Login'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('plain /register still defaults to the create-account form',
      (tester) async {
    await _pump(tester, _Repo(), '/register');
    expect(find.text('Create account'), findsOneWidget);
  });

  testWidgets('Profile page "Log In" (no signed-in user) opens the login form',
      (tester) async {
    await _pump(tester, _Repo(), '/profile');
    expect(find.text('Log In'), findsOneWidget);
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Create account'), findsNothing);
  });

  testWidgets(
      'forgot-password back arrow has an accessible name and opens login',
      (tester) async {
    await _pump(tester, _Repo(), '/forgot-password');
    expect(find.byTooltip('Back'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });
}

class _SignedOut extends AuthSessionController {
  @override
  Future<UserProfile?> build() async => null;
}
