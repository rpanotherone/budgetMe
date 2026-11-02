import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    this.errorText,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
    this.inputFormatters,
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

  /// Inline validation message (danger border + message, announced to screen readers).
  final String? errorText;
  final TextInputAction? textInputAction;

  /// Called on the keyboard's Done/Enter key (Enter submits the form).
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // The visible label is exposed once, as the field's accessible name (below), not as a separate node.
        ExcludeSemantics(child: Text(label, style: context.bmText.label)),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          textField: true,
          child: TextField(
            controller: controller,
            enabled: enabled,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            textInputAction: textInputAction,
            autofillHints: autofillHints,
            inputFormatters: inputFormatters,
            obscureText: obscureText,
            keyboardType: keyboardType,
            maxLines: obscureText ? 1 : maxLines,
            style: TextStyle(color: context.bm.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              errorText: errorText,
              errorMaxLines: 4,
              errorStyle: TextStyle(
                color: context.bm.dangerText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              prefixIcon: icon == null
                  ? null
                  : Icon(icon, size: 18, color: context.bm.textTertiary),
              prefixText: prefixText,
              prefixStyle: TextStyle(
                color: context.bm.textSecondary,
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
