import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/auth_fakes.dart';

/// FE-015: the register/login toggle lives in the URL.
void main() {
  Future<GoRouter> pump(WidgetTester tester, String start) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: start,
      routes: <RouteBase>[
        GoRoute(
          path: '/register',
          builder: (_, state) => RegisterPage(
            startInLoginMode: state.uri.queryParameters['mode'] == 'login',
          ),
        ),
      ],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        secureStorageProvider.overrideWithValue(FakeSecureStorage()),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    return router;
  }

  String loc(GoRouter r) => r.routeInformationProvider.value.uri.toString();

  testWidgets('toggle updates the URL with replace (no back-stack entries)',
      (tester) async {
    final router = await pump(tester, '/register');
    expect(find.text('Create account'), findsOneWidget);

    await tester.tap(find.text('Already have an account? Log in'));
    await tester.pumpAndSettle();
    expect(loc(router), '/register?mode=login');
    expect(find.text('Welcome back'), findsOneWidget);
    expect(router.canPop(), isFalse);

    await tester.tap(find.text('Need an account? Register'));
    await tester.pumpAndSettle();
    expect(loc(router), '/register');
    expect(find.text('Create account'), findsOneWidget);
    expect(router.canPop(), isFalse);
  });

  testWidgets('reload on the login URL keeps login mode', (tester) async {
    await pump(tester, '/register?mode=login');
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Full name'), findsNothing);
  });
}
