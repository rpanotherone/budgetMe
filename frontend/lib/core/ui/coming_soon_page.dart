import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_back_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/layout/bm_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Build-time switch for the MVP launch gate: screens whose backend is not built run on sample data and must never
/// show fake numbers as real. `--dart-define=SHOW_SAMPLE_SCREENS=true` shows them again (development only).
const bool showSampleScreens =
    bool.fromEnvironment('SHOW_SAMPLE_SCREENS', defaultValue: false);

/// Shown instead of a sample-data screen (Reports, Loans, ...) at MVP launch.
class ComingSoonPage extends StatelessWidget {
  const ComingSoonPage({required this.title, this.description, super.key});

  final String title;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final text = context.bmText;
    return BmScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: BmBackButton(onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/home');
              }
            }),
          ),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.hourglass_top_rounded,
                      size: 48, color: context.bm.textTertiary),
                  const SizedBox(height: 16),
                  Text(title,
                      textAlign: TextAlign.center, style: text.pageTitle),
                  const SizedBox(height: 8),
                  Text(
                    description ??
                        '$title is coming soon. It is not part of this first version.',
                    textAlign: TextAlign.center,
                    style: text.body,
                  ),
                ],
              ),
            ),
          ),
          BmButton(label: 'Back to Home', onPressed: () => context.go('/home')),
        ],
      ),
    );
  }
}
