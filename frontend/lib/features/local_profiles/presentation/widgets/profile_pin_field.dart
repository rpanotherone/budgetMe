import 'dart:async';

import 'package:spenticals/core/local/local_profile_providers.dart';
import 'package:spenticals/core/widgets/inputs/bm_pin_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// [BmPinField] for the open profile's PIN: offers biometrics when the profile turned them on. A successful check fills
/// the PIN in and calls [onBiometricAccepted]; the PIN is still verified (with its lockout) by whoever uses it.
class ProfilePinField extends ConsumerStatefulWidget {
  const ProfilePinField({
    required this.controller,
    this.label = 'PIN',
    this.enabled = true,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.onBiometricAccepted,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onBiometricAccepted;

  @override
  ConsumerState<ProfilePinField> createState() => _ProfilePinFieldState();
}

class _ProfilePinFieldState extends ConsumerState<ProfilePinField> {
  bool _biometric = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final auth = ref.read(localAuthControllerProvider);
      final on = await auth.biometricEnabledFor(auth.openProfileId);
      if (mounted && on) setState(() => _biometric = true);
    } catch (_) {
      // No open profile or no secure storage: the PIN is typed.
    }
  }

  Future<void> _useBiometric() async {
    String? pin;
    try {
      final auth = ref.read(localAuthControllerProvider);
      pin = await auth.pinFromBiometric(auth.openProfileId);
    } catch (_) {
      return; // The PIN is typed instead.
    }
    if (pin == null || !mounted) return;
    widget.controller.text = pin;
    widget.onBiometricAccepted?.call();
  }

  @override
  Widget build(BuildContext context) => BmPinField(
        controller: widget.controller,
        label: widget.label,
        enabled: widget.enabled,
        textInputAction: widget.textInputAction,
        onSubmitted: widget.onSubmitted,
        onBiometric: _biometric ? () => unawaited(_useBiometric()) : null,
      );
}
