import 'package:budgetme/app/router.dart';
import 'package:budgetme/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BudgetMeApp extends ConsumerWidget {
  const BudgetMeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'BudgetMe',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
