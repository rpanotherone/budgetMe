import 'dart:io';
import 'dart:ui' as ui;

import 'package:budgetme/core/theme/app_theme.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:budgetme/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/support/page_harness.dart';

/// Developer tool: SCREENSHOT_DIR=<dir> flutter test tool/screenshots_p0l_test.dart (390 px, dark + light).
void main() {
  final out = Platform.environment['SCREENSHOT_DIR'];
  setUpAll(loadRoboto);
  final pages = <String, Widget>{
    'budget_allocate': const BudgetPlanPage(),
    'budget_review': const BudgetPlanPage(reviewing: true),
    'expense_default': const AddExpensePage(
        initialReceipt: ReceiptPlaceholder('receipt_pizza_palace.jpg', 1258291)),
    'expense_toolarge':
        const AddExpensePage(initialReceipt: ReceiptPlaceholder('b.pdf', 11 << 20)),
  };
  for (final p in pages.entries) {
    for (final t in <String, ThemeData Function()>{
      'dark': buildDarkTheme,
      'light': buildLightTheme
    }.entries) {
      testWidgets('shot ${p.key} ${t.key}', (tester) async {
        final key = GlobalKey();
        await pumpAppPage(tester, '/x', RepaintBoundary(key: key, child: p.value),
            size: const Size(390, 1000),
            theme: t.value(),
            overrides: [
              clockProvider.overrideWithValue(() => DateTime(2026, 10, 29, 9)),
            ]);
        drainOverflow(tester);
        await tester.runAsync(() async {
          final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await b.toImage();
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          final f = File('$out/${p.key}-${t.key}.png');
          f.parent.createSync(recursive: true);
          f.writeAsBytesSync(d!.buffer.asUint8List());
        });
      }, skip: out == null);
    }
  }
}
