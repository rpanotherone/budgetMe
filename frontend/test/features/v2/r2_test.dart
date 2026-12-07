import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/page_harness.dart';

void main() {
  setUpAll(loadRoboto);

  testWidgets('R2-1: /transactions at 320x568, text 2.0x has no overflow',
      (tester) async {
    await pumpAppPage(tester, '/transactions', const TransactionsPage(),
        size: const Size(320, 568), textScale: 2.0);
    final e = tester.takeException();
    expect(e, isNull, reason: e is FlutterError ? e.toStringDeep() : '$e');
  });
}
