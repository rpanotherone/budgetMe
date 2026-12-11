import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/inputs/bm_secret_field.dart';
import 'package:flutter/material.dart';

/// The one PIN input. Pass [onBiometric] where biometrics can stand in for typing it.
class BmPinField extends StatelessWidget {
  const BmPinField({
    required this.controller,
    this.label = 'PIN',
    this.enabled = true,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.onBiometric,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onBiometric;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        BmSecretField(
          label: label,
          hint: '••••',
          noun: 'PIN',
          controller: controller,
          enabled: enabled,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
        ),
        if (onBiometric != null) ...<Widget>[
          const SizedBox(height: 8),
          BmButton(
            label: 'Use biometrics',
            icon: Icons.fingerprint_rounded,
            variant: BmButtonVariant.secondary,
            onPressed: enabled ? onBiometric : null,
          ),
        ],
      ],
    );
  }
}
