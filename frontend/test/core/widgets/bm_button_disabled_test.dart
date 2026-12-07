import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// R4-4: a disabled button must look disabled, not like an enabled secondary button.
void main() {
  for (final light in <bool>[false, true]) {
    testWidgets('disabled BmButton is visibly muted (${light ? 'light' : 'dark'})',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: light ? buildLightTheme() : buildDarkTheme(),
        home: const Scaffold(
          body: Column(children: <Widget>[
            BmButton(label: 'Enabled', onPressed: _noop),
            BmButton(label: 'Disabled'),
            BmButton(
                label: 'Disabled secondary',
                variant: BmButtonVariant.secondary),
          ]),
        ),
      ));
      final c = light ? BmColors.light : BmColors.dark;
      ButtonStyle style(String l) => tester
          .widget<TextButton>(
              find.ancestor(of: find.text(l), matching: find.byType(TextButton)))
          .style!;
      final disabled = style('Disabled');
      final bg = disabled.backgroundColor!.resolve(<WidgetState>{WidgetState.disabled});
      final fg = disabled.foregroundColor!.resolve(<WidgetState>{WidgetState.disabled});
      expect(bg, c.brand.withValues(alpha: 0.35));
      expect(fg!.a, lessThan(1));
      final sec = style('Disabled secondary')
          .backgroundColor!
          .resolve(<WidgetState>{WidgetState.disabled});
      expect(sec, isNot(c.card));
      expect(sec!.a, closeTo(c.field.a * 0.5, 0.01)); // half the normal fill
    });
  }
}

void _noop() {}
