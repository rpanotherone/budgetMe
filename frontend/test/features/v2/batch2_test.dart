import 'package:spenticals/features/notifications/presentation/pages/notifications_page.dart';
import 'package:spenticals/features/reports/presentation/pages/reports_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  testWidgets('Notifications (v2): tabs filter, unread tint, Mark all read',
      (tester) async {
    await pumpAppPage(tester, '/notifications', const NotificationsPage(),
        size: const Size(430, 1600));
    drainOverflow(tester);
    expect(find.text('All · 3 new'), findsOneWidget);
    expect(find.text('Food is at 92%'), findsOneWidget);
    expect(find.text('1 recurring item added'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Unread')), findsNWidgets(3));
    await tester.tap(find.bySemanticsLabel('Budget alerts notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Groceries is at 80%'), findsOneWidget);
    expect(find.text('1 recurring item added'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Recurring notifications'));
    await tester.pumpAndSettle();
    expect(find.text('1 recurring item added'), findsOneWidget);
    expect(find.text('Food is at 92%'), findsNothing);
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(find.text('All'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Unread')), findsNothing);
  });
}
