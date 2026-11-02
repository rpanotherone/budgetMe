import 'dart:io';
import 'dart:ui' as ui;

import 'package:budgetme/core/mock/mock_scenario.dart';
import 'package:budgetme/core/theme/app_theme.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/features/auth/data/auth_repository.dart';
import 'package:budgetme/features/home/presentation/pages/home_page.dart';
import 'package:budgetme/features/transactions/presentation/pages/transactions_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/support/auth_fakes.dart';
import '../test/support/page_harness.dart';

void main() {
  final out = Platform.environment['SCREENSHOT_DIR'];
  setUpAll(loadRoboto);
  final cases = <String, (Widget, Size, double)>{};
  for (final s in MockScenario.values) {
    cases['home-${s.name}'] = (HomePage(scenario: s), const Size(390, 844), 1.0);
    cases['tx-${s.name}'] = (TransactionsPage(scenario: s), const Size(390, 844), 1.0);
  }
  for (final k in [1.3, 1.5, 2.0]) {
    cases['home-data-x$k'] = (const HomePage(), const Size(390, 844), k);
  }
  cases['tx-data-x1.3'] = (const TransactionsPage(), const Size(390, 844), 1.3);
  cases['home-data-1200'] = (const HomePage(), const Size(1200, 800), 1.0);
  cases['home-data-1024'] = (const HomePage(), const Size(1024, 800), 1.0);
  for (final c in cases.entries) {
    for (final t in {'dark': buildDarkTheme, 'light': buildLightTheme}.entries) {
      testWidgets('shot ${c.key} ${t.key}', (tester) async {
        final key = GlobalKey();
        final loading = c.key.endsWith('loading');
        await pumpAppPage(tester, '/x', RepaintBoundary(key: key, child: c.value.$1),
            size: c.value.$2, textScale: c.value.$3, theme: t.value(), settle: !loading,
            overrides: [
              clockProvider.overrideWithValue(() => DateTime(2026, 3, 15, 9, 30)),
              authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
            ]);
        if (loading) await tester.pump(const Duration(milliseconds: 100));
        drainOverflow(tester);
        await tester.runAsync(() async {
          final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await b.toImage();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          final f = File('$out/${c.key}-${t.key}.png');
          f.parent.createSync(recursive: true);
          f.writeAsBytesSync(data!.buffer.asUint8List());
        });
      }, skip: out == null);
    }
  }
}
