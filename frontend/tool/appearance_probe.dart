// NOT FOR RELEASE: dev-only web-release probe for the Appearance feature (no backend/login needed):
//   flutter build web --release -t tool/appearance_probe.dart
import 'package:budgetme/core/theme/app_theme.dart';
// Used by the FE-065 e2e proof (select Dark, reload, localStorage + persistence).
import 'package:budgetme/app/bootstrap.dart' show bootstrapWith;
import 'package:budgetme/core/theme/theme_mode_controller.dart';
import 'package:budgetme/features/users/presentation/widgets/appearance_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() => bootstrapWith(const _Probe());

class _Probe extends ConsumerWidget {
  const _Probe();
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: ref.watch(themeModeProvider),
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showAppearanceSheet(c),
                child: const Text('Open Appearance'),
              ),
            ),
          ),
        ),
      );
}
