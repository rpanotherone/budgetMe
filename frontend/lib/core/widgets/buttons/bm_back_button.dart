import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';

/// Plain 48 dp back arrow (no filled circle), accessible name "Back".
class BmBackButton extends StatelessWidget {
  const BmBackButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Back',
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: onPressed,
      color: context.bm.textPrimary,
      icon: const Icon(Icons.arrow_back_rounded),
    );
  }
}
