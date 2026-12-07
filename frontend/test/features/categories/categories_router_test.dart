import 'package:spenticals/app/spenticals_app.dart';
import 'package:spenticals/app/router.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/categories/presentation/pages/categories_page.dart';
import 'package:spenticals/features/icons/presentation/pages/icon_manager_page.dart';
import 'package:spenticals/features/onboarding/data/onboarding_storage.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';
import '../../support/categories_fakes.dart';
import '../../support/groups_fakes.dart';
import '../../support/scripted_auth.dart';

class _SignedIn extends AuthSessionController {
  @override
  Future<UserProfile?> build() async =>
      const UserProfile(id: '1', email: 'ada@example.com', fullName: 'Ada');
}

class _SignedOut extends AuthSessionController {
  @override
  Future<UserProfile?> build() async => null;
}

/// The real router and app shell, with the session, groups and categories faked.
Future<ProviderContainer> _pumpApp(
  WidgetTester tester, {
  required bool signedIn,
}) async {
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      authSessionControllerProvider
          .overrideWith(() => signedIn ? _SignedIn() : _SignedOut()),
      secureStorageProvider.overrideWithValue(FakeSecureStorage()),
      onboardingStorageProvider.overrideWithValue(SeenOnboarding(true)),
      ...groupsOverrides(),
      ...categoriesOverrides(),
    ],
    child: const SpenticalsApp(),
  ));
  await tester.pumpAndSettle();
  drainLayoutExceptions(tester);
  return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
}

void main() {
  group('signed in', () {
    testWidgets('/categories and /categories/:id/edit resolve to their pages',
        (tester) async {
      final c = await _pumpApp(tester, signedIn: true);
      final router = c.read(routerProvider);

      router.go('/categories');
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      expect(find.byType(CategoriesPage), findsOneWidget);
      expect(find.text('Groceries'), findsOneWidget);

      // The category travels as the path parameter: a deep link shows the real category.
      router.go('/categories/sys-groceries/edit');
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      expect(find.byType(IconManagerPage), findsOneWidget);
      expect(find.text('Edit category'), findsOneWidget);
      expect(find.text('Preview | Default category'), findsOneWidget);
    });

    testWidgets('Edit from the list pushes the icon manager and Back returns',
        (tester) async {
      final c = await _pumpApp(tester, signedIn: true);
      final router = c.read(routerProvider);
      router.go('/categories');
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      await tester.tap(find.byTooltip('Actions for Transport'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit name, icon and colour'));
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      expect(find.byType(IconManagerPage), findsOneWidget);
      expect(router.canPop(), isTrue);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      expect(find.byType(CategoriesPage), findsOneWidget);
    });

    testWidgets('a deep link to a missing category says so', (tester) async {
      final c = await _pumpApp(tester, signedIn: true);
      c.read(routerProvider).go('/categories/not-there/edit');
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      expect(find.text('Category not found'), findsOneWidget);
    });

    testWidgets('the old /icon-manager route is gone (default deny / 404)',
        (tester) async {
      final c = await _pumpApp(tester, signedIn: true);
      c.read(routerProvider).go('/icon-manager');
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      expect(find.byType(IconManagerPage), findsNothing);
    });

    testWidgets('Profile Categories row reaches the list', (tester) async {
      final c = await _pumpApp(tester, signedIn: true);
      c.read(routerProvider).go('/profile');
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      await tester.ensureVisible(find.text('Categories').first);
      await tester.tap(find.text('Categories').first);
      await tester.pumpAndSettle();
      drainLayoutExceptions(tester);
      expect(find.byType(CategoriesPage), findsOneWidget);
    });
  });

  group('signed out: the default-deny guard covers the Categories routes', () {
    for (final path in <String>[
      '/categories',
      '/categories/sys-groceries/edit',
    ]) {
      testWidgets(path, (tester) async {
        final c = await _pumpApp(tester, signedIn: false);
        c.read(routerProvider).go(path);
        await tester.pumpAndSettle();
        drainLayoutExceptions(tester);
        expect(find.byType(RegisterPage), findsOneWidget);
        expect(find.byType(CategoriesPage), findsNothing);
        expect(find.byType(IconManagerPage), findsNothing);
      });
    }
  });
}
