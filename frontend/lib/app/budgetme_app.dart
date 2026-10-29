import 'dart:ui' as ui;

import 'package:budgetme/app/router.dart';
import 'package:budgetme/core/theme/app_theme.dart';
import 'package:budgetme/core/theme/theme_mode_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BudgetMeApp extends ConsumerWidget {
  const BudgetMeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool reduceMotion =
        ui.PlatformDispatcher.instance.accessibilityFeatures.disableAnimations;
    return MaterialApp.router(
      title: 'BudgetMe',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ref.watch(themeModeProvider),
      // 250 ms lerp of every colour role when the mode changes; none with reduce-motion.
      themeAnimationDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 250),
      themeAnimationCurve: Curves.easeInOut,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
