import 'package:budgetme/app/router.dart';
import 'package:budgetme/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BudgetMeApp extends ConsumerWidget {
  const BudgetMeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'BudgetMe',
      debugShowCheckedModeBanner: false,
      // The light theme is not wired until its designs are approved (lightThemeApproved); dark only for now.
      theme: buildDarkTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: lightThemeApproved ? ThemeMode.system : ThemeMode.dark,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
