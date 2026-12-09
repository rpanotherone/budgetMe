import 'package:spenticals/features/notifications/presentation/pages/notifications_page.dart';
import 'package:spenticals/features/reports/presentation/pages/reports_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  testWidgets('Reports (v2): six-month card, where it went, tip, Export',
      (tester) async {
    final router = await pumpAppPage(tester, '/reports', const ReportsPage(),
        size: const Size(430, 2600));
    drainOverflow(tester);
    expect(find.text('Spent, last 6 months'), findsOneWidget);
    expect(find.text('₹1,84,200'), findsOneWidget);
    expect(find.text('8% less than before'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Monthly spend: Jun')), findsOneWidget);
    expect(find.textContaining('WHERE IT WENT IN'), findsOneWidget);
    expect(find.text('46%'), findsOneWidget); // Rent of ₹32,550
    expect(find.textContaining('Tip: Transport fell 30%'), findsOneWidget);
    // kept: period pills, stats, category breakdown, trend
    expect(find.text('CATEGORY BREAKDOWN'), findsOneWidget);
    await tester.tap(find.byTooltip('Export report'));
    await tester.pumpAndSettle();
    expect(find.text('ROUTE:/export'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });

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
