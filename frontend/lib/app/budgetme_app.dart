import 'package:budgetme/app/router.dart';
import 'package:budgetme/app/theme.dart';
import 'package:flutter/material.dart';

class BudgetMeApp extends StatelessWidget {
  const BudgetMeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'BudgetMe',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      routerConfig: appRouter,
    );
  }
}
