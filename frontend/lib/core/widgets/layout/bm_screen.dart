import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/widgets/layout/bm_page.dart';
import 'package:flutter/material.dart';

class BmScreen extends StatelessWidget {
  const BmScreen({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.gradient = false,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final bool gradient;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.surface,
          gradient: gradient
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    Color(0xFF2A0F6E),
                    AppColors.midnight,
                  ],
                  stops: <double>[0, 0.62],
                )
              : null,
        ),
        child: SafeArea(
          child: BmWidthCap(
            child: Padding(
              padding: padding,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
