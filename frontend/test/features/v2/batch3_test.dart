import 'package:budgetme/features/investments/presentation/pages/investments_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  testWidgets('Investments (v2): portfolio card and holdings from repository',
      (tester) async {
    await pumpAppPage(tester, '/investments', const InvestmentsPage(),
        size: const Size(430, 2400));
    drainOverflow(tester);
    expect(find.text('Current value'), findsOneWidget);
    expect(find.text('₹1,24,800'), findsOneWidget);
    expect(find.text('+₹14,300 (12.9%) overall'), findsOneWidget);
    for (final t in <String>['Mutual funds', 'PPF', 'Stocks', 'Fixed deposit']) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    expect(find.text('−2.4%'), findsOneWidget);
    expect(find.text('SIPs this month'), findsOneWidget);
    expect(find.text('XIRR overall'), findsOneWidget); // kept
    expect(find.text('Reliance Ind.'), findsNothing); // hard-coded rows gone
  });
}
