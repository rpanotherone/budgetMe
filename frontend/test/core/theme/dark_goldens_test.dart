import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:spenticals/features/auth/presentation/pages/otp_page.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:spenticals/features/categories/presentation/pages/categories_page.dart';
import 'package:spenticals/features/groups/presentation/pages/groups_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/investments/presentation/pages/investments_page.dart';
import 'package:spenticals/features/notifications/presentation/pages/notifications_page.dart';
import 'package:spenticals/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';
import '../../support/page_harness.dart';

/// Dark-theme pixel guard. The goldens were generated BEFORE the colour refactor to semantic roles (BmColors); the
/// refactor and any later light-theme work must leave these dark renderings unchanged. Regenerate deliberately with
/// `flutter test --update-goldens test/core/theme/dark_goldens_test.dart` only for an intended dark change.
///
/// Rendered with the real Roboto from the Flutter SDK, so run on the same OS/Flutter version that generated them.
void main() {
  setUpAll(() async {
    expect(await loadRoboto(), isTrue);
  });

  final pages = <String, Widget>{
    'home': const HomePage(),
    'transactions': const TransactionsPage(),
    'add_expense': const AddExpensePage(),
    'profile': const ProfilePage(),
    'budget_plan': const BudgetPlanPage(),
    'categories': const CategoriesPage(),
    'groups': const GroupsPage(),
    'investments': const InvestmentsPage(),
    'notifications': const NotificationsPage(),
    'register': const RegisterPage(),
    'login': const RegisterPage(startInLoginMode: true),
    'otp': const OtpPage(),
    'forgot': const ForgotPasswordPage(),
    'onboarding': const OnboardingPage(),
  };

  for (final e in pages.entries) {
    testWidgets('dark golden: ${e.key}', (tester) async {
      await pumpAppPage(
        tester,
        '/${e.key}',
        e.value,
        size: const Size(390, 844),
        overrides: [
          clockProvider.overrideWithValue(() => DateTime(2026, 3, 15, 9, 30)),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        ],
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/dark_${e.key}.png'),
      );
    });
  }
}
