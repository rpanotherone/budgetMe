import 'package:spenticals/app/spenticals_app.dart';
import 'package:spenticals/core/monitoring/error_hook.dart';
import 'package:spenticals/core/theme/theme_mode_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> bootstrap() => bootstrapWith(const SpenticalsApp());

/// Starts the app with [root] (the real app, or a probe in tool/).
Future<void> bootstrapWith(Widget root) async {
  WidgetsFlutterBinding.ensureInitialized();
  installErrorHook();

  // Read the saved appearance BEFORE the first frame so there is no flash of the wrong theme. Never throws.
  final themeMode = await loadSavedThemeMode();

  runApp(
    ProviderScope(
      overrides: <Override>[
        initialThemeModeProvider.overrideWithValue(themeMode),
      ],
      child: root,
    ),
  );
}
