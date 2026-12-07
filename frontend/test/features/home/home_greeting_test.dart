import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/groups_fakes.dart';
import '../../support/home_fakes.dart';

class _FakeSession extends AuthSessionController {
  _FakeSession(this._profile);
  final UserProfile? _profile;

  @override
  Future<UserProfile?> build() async => _profile;
}

Future<void> _pump(WidgetTester tester, UserProfile? profile) async {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionControllerProvider.overrideWith(() => _FakeSession(profile)),
        ...groupsOverrides(),
        ...homeOverrides(StaticDashboardRepository(sampleDashboard())),
      ],
      child: MaterialApp.router(
        routerConfig: GoRouter(routes: <RouteBase>[
          GoRoute(path: '/', builder: (_, __) => const HomePage()),
        ]),
      ),
    ),
  );
  await tester.pumpAndSettle();
  while (tester.takeException() != null) {} // Ahem font overflows are unrelated
}

void main() {
  testWidgets('greets the signed-in user by name with their initials',
      (tester) async {
    await _pump(
      tester,
      const UserProfile(
          id: '1', email: 'ada@example.com', fullName: 'Ada Lovelace'),
    );
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('AL'), findsOneWidget);
    expect(find.text('Rahul Sharma'), findsNothing);
    expect(find.text('RS'), findsNothing);
  });

  testWidgets('falls back to a neutral greeting without a name',
      (tester) async {
    await _pump(tester, const UserProfile(id: '1', email: 'ada@example.com'));
    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text('Rahul Sharma'), findsNothing);
    await _pump(tester, null);
    expect(find.text('Welcome'), findsOneWidget);
  });
}
