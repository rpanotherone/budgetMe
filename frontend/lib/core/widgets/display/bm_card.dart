import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/app_radius.dart';
import 'package:flutter/material.dart';

class BmCard extends StatelessWidget {
  const BmCard({
    required this.child,
    this.padding = const EdgeInsets.all(14),
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.bm.card,
        border: Border.all(color: context.bm.border),
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: context.bm.shadow,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}
