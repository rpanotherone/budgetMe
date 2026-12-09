import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:spenticals/features/insights/presentation/pages/insights_page.dart';
import 'package:spenticals/features/receipts/presentation/pages/receipt_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';

import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  final pages = <String, (Widget, List<String>)>{
    '/insights': (
      const InsightsPage(),
      <String>['Insights', 'Food will cross its envelope', 'Move to Savings'],
    ),
    '/receipt': (
      const ReceiptPage(),
      <String>['Receipt', 'Big Basket', 'Use details', 'Retake'],
    ),
  };

  for (final e in pages.entries) {
    for (final light in <bool>[false, true]) {
      testWidgets('${e.key} renders key copy (${light ? 'light' : 'dark'})',
          (tester) async {
        await pumpAppPage(tester, e.key, e.value.$1,
            theme: light ? buildLightTheme() : buildDarkTheme());
        expect(drainOverflow(tester), 0);
        for (final t in e.value.$2) {
          expect(find.textContaining(t), findsWidgets, reason: t);
        }
      });
    }
  }

  testWidgets('centre + in the bottom nav opens Add expense', (tester) async {
    final router = await pumpAppPage(tester, '/home', const HomePage(),
        size: const Size(430, 1000));
    drainOverflow(tester);
    await tester.tap(find.descendant(
        of: find.byType(BmBottomNav),
        matching: find.byType(FloatingActionButton)));
    await tester.pumpAndSettle();
    expect(find.text('ROUTE:/add-expense'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });

  testWidgets('receipt: Use details on a deep link (empty stack) goes Home',
      (tester) async {
    await pumpAppPage(tester, '/receipt', const ReceiptPage());
    await tester.tap(find.text('Use details'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('ROUTE:/home'), findsOneWidget);
  });

  for (final e in <String, Widget>{
    '/home': const HomePage(),
    '/profile': const ProfilePage(),
    '/transactions': const TransactionsPage(),
  }.entries) {
    testWidgets('${e.key}: dark small text avoids textTertiary, passes 4.5:1',
        (tester) async {
      await pumpAppPage(tester, e.key, e.value, size: const Size(430, 2000));
      drainOverflow(tester);
      const c = BmColors.dark;
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        final color = t.style?.color;
        if (color == null || (t.style?.fontSize ?? 14) > 13) continue;
        expect(color, isNot(c.textTertiary), reason: t.data);
      }
      final worstBg = Color.alphaBlend(c.cardHigh, c.surface);
      expect(BmColors.contrastRatio(c.textSecondary, worstBg),
          greaterThanOrEqualTo(4.5));
    });
  }
}
