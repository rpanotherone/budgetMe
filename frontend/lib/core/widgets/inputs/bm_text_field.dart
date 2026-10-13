import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class BmTextField extends StatelessWidget {
  const BmTextField({
    required this.label,
    required this.hint,
    this.icon,
    this.trailing,
    this.obscureText = false,
    this.keyboardType,
    this.prefixText,
    this.controller,
    this.onChanged,
    this.enabled = true,
    this.maxLines = 1,
    super.key,
  });

  final String label;
  final String hint;
  final IconData? icon;
  final Widget? trailing;
  final bool obscureText;
  final TextInputType? keyboardType;
  final String? prefixText;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // The visible label is exposed once, as the field's accessible name (below), not as a separate node.
        ExcludeSemantics(child: Text(label, style: AppTextStyles.label)),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          textField: true,
          child: TextField(
            controller: controller,
            enabled: enabled,
            onChanged: onChanged,
            obscureText: obscureText,
            keyboardType: keyboardType,
            maxLines: obscureText ? 1 : maxLines,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: icon == null
                  ? null
                  : Icon(icon, size: 18, color: AppColors.textTertiary),
              prefixText: prefixText,
              prefixStyle: const TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
              suffixIcon: trailing,
            ),
          ),
        ),
      ],
    );
  }
}
