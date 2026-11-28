import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ui_harness.dart';

/// UI-V1: visual-regression baselines for the key screens at 390 px (phone) and 1024 px (tablet/desktop).
/// NOTE: flutter_test renders text with the Ahem font (solid blocks), so these goldens guard layout, colour,
/// spacing and structure, not glyph shapes. Regenerate with:
///   flutter test --update-goldens test/ui/golden_test.dart
/// The app has a single (dark) theme, so there is no light-mode golden.
void main() {
  const screens = <String, String>{
    'onboarding': '/',
    'register': '/register',
    'login': '/login',
    'otp': '/otp',
    'forgot_password': '/forgot-password',
    'home': '/home',
    'transactions': '/transactions',
    'budget_plan': '/budget-plan',
    'add_expense': '/add-expense',
    'groups': '/groups',
    'profile': '/profile',
  };
  for (final width in <double>[390, 1024]) {
    for (final e in screens.entries) {
      final signedIn = !['/', '/register', '/login', '/otp', '/forgot-password']
          .contains(e.value);
      uiTest('UI-V1 golden ${e.key} @${width.toInt()}px', (tester) async {
        final height = width == 390 ? 844.0 : 768.0;
        final app = await pumpUi(tester, e.value,
            width: width, height: height, signedIn: signedIn);
        // Ahem is wider than Roboto, so some headers overflow in the test font; the debug stripes are
        // deterministic and the real-font overflow check lives in layout_matrix_test.dart.
        app.finish();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../goldens/${e.key}_${width.toInt()}.png'),
        );
      });
    }
  }
}
