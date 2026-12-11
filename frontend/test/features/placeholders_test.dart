import 'package:spenticals/features/notifications/presentation/pages/notifications_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/page_harness.dart';

/// A2: no tappable is a silent no-op. Each placeholder control reacts visibly.
void main() {
  setUpAll(loadRoboto);

  Future<void> expectSoon(
    WidgetTester tester,
    Finder control,
    String feature,
  ) async {
    await tester.ensureVisible(control.first);
    await tester.tap(control.first);
    await tester.pump();
    expect(find.text('$feature is coming soon'), findsOneWidget,
        reason: feature);
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
        .clearSnackBars();
    await tester.pump();
  }

  testWidgets('Notifications', (tester) async {
    await pumpAppPage(tester, '/notifications', const NotificationsPage(),
        size: const Size(430, 2400));
    // Notifications are real since 0.4.0 (see test/features/v2/batch2_test.dart).
    expect(find.bySemanticsLabel('View budget'), findsWidgets);
  });

  group('Profile', () {
    testWidgets('settings rows are explicit placeholders', (tester) async {
      await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2000));
      drainOverflow(tester);
      await expectSoon(tester, find.bySemanticsLabel(RegExp('^Currency')),
          'Currency settings');
      await expectSoon(
          tester, find.bySemanticsLabel('Change Password'), 'Change password');
      await expectSoon(tester, find.bySemanticsLabel(RegExp('^Language')),
          'Language settings');
    });

  });
}
