import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';

import '../support/page_harness.dart';
import 'package:spenticals/app/router.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/features/legal/presentation/pages/privacy_policy_page.dart';

void main() {
  test('debug and test builds still show unfinished controls', () {
    expect(showUnfinishedControls, isTrue);
  });

  test('the privacy policy is reachable in every auth state', () {
    for (final local in <bool>[true, false]) {
      for (final signedIn in <bool>[true, false]) {
        expect(
          resolveRedirect(
            location: '/privacy',
            sessionLoading: false,
            authenticated: signedIn,
            onboardingSeen: false,
            localMode: local,
          ),
          isNull,
        );
      }
    }
  });

  test('the policy names the support address', () {
    expect(privacySections.last.$2, contains(supportEmail));
  });

  for (final (path, page) in <(String, Widget)>[
    ('/home', const HomePage()),
    ('/profile', const ProfilePage()),
    ('/add-expense', const AddExpensePage()),
  ]) {
    testWidgets('store build: $path has no dead controls', (tester) async {
      showUnfinishedControls = false;
      addTearDown(() => showUnfinishedControls = true);
      await pumpAppPage(tester, path, page, size: const Size(430, 2400));
      drainOverflow(tester);
      for (final dead in <String>[
        'Coming soon',
        'Investments',
        'Insights',
        'Rules',
        'Change Password',
        'Biometric Login',
        'Notifications',
        'Split',
        'Bills',
      ]) {
        expect(find.text(dead), findsNothing, reason: '$dead on $path');
      }
      if (path == '/profile') {
        for (final real in <String>['Loans & EMIs', 'Recurring', 'Reports', 'Export data']) {
          expect(find.text(real), findsOneWidget, reason: real);
        }
        expect(find.text('Privacy policy'), findsOneWidget);
        expect(find.text('Groups'), findsOneWidget);
      }
    });
  }
}
