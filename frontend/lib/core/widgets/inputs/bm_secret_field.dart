import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:flutter/material.dart';

/// The one input for anything typed hidden (password or PIN): a [BmTextField] with a show/hide button.
class BmSecretField extends StatefulWidget {
  const BmSecretField({
    required this.label,
    required this.controller,
    this.hint = '••••••••',
    this.noun = 'password',
    this.icon = Icons.lock_rounded,
    this.keyboardType,
    this.enabled = true,
    this.errorText,
    this.invalid = false,
    this.autofillHints,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final String hint;

  /// What the button says it shows: "password" or "PIN".
  final String noun;
  final IconData? icon;
  final TextInputType? keyboardType;
  final bool enabled;
  final String? errorText;
  final bool invalid;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<BmSecretField> createState() => _BmSecretFieldState();
}

class _BmSecretFieldState extends State<BmSecretField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    return BmTextField(
      label: widget.label,
      hint: widget.hint,
      icon: widget.icon,
      controller: widget.controller,
      keyboardType: widget.keyboardType,
      enabled: widget.enabled,
      errorText: widget.errorText,
      invalid: widget.invalid,
      autofillHints: widget.autofillHints,
      textInputAction: widget.textInputAction,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      obscureText: !_visible,
      trailing: IconButton(
        tooltip: '${_visible ? 'Hide' : 'Show'} ${widget.noun}',
        onPressed: () => setState(() => _visible = !_visible),
        icon: Icon(
          _visible ? Icons.visibility_off_rounded : Icons.visibility_rounded,
          color: context.bm.textTertiary,
          size: 18,
        ),
      ),
    );
  }
}
