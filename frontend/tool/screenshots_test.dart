// DEV-ONLY screenshot helper (writes PNGs only when SCREENSHOT_DIR is set). Not part of the app or release builds.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/support/auth_fakes.dart';
import '../test/support/page_harness.dart';

/// Developer tool, not part of the suite: renders key pages in light and dark at 360 / 430 / 1024 px to PNG files.
///   SCREENSHOT_DIR=/some/dir flutter test tool/screenshots_test.dart
/// Skipped unless SCREENSHOT_DIR is set. Uses the real Roboto + Material icons (same renderer as the goldens).
void main() {
  final out = Platform.environment['SCREENSHOT_DIR'];
  setUpAll(loadRoboto);

  final pages = <String, Widget>{
    'home': const HomePage(),
    'transactions': const TransactionsPage(),
    'add_expense': const AddExpensePage(),
    'profile': const ProfilePage(),
    'login': const RegisterPage(startInLoginMode: true),
  };
  final sizes = <String, Size>{
    '360': const Size(360, 780),
    '430': const Size(430, 900),
    '1024': const Size(1024, 800),
  };
  final themes = <String, ThemeData Function()>{
    'dark': buildDarkTheme,
    'light': buildLightTheme,
  };

  for (final p in pages.entries) {
    for (final s in sizes.entries) {
      for (final t in themes.entries) {
        testWidgets('shot ${p.key} ${s.key} ${t.key}', (tester) async {
          final key = GlobalKey();
          await pumpAppPage(
            tester,
            '/${p.key}',
            RepaintBoundary(key: key, child: p.value),
            size: s.value,
            theme: t.value(),
            overrides: [
              clockProvider
                  .overrideWithValue(() => DateTime(2026, 3, 15, 9, 30)),
              authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
            ],
          );
          drainOverflow(tester);
          await tester.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            final file = File('$out/${p.key}-${s.key}-${t.key}.png');
            file.parent.createSync(recursive: true);
            file.writeAsBytesSync(data!.buffer.asUint8List());
          });
        }, skip: out == null);
      }
    }
  }
}
