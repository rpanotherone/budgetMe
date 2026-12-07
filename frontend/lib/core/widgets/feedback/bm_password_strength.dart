import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/validation/validators.dart';
import 'package:flutter/material.dart';

/// "Password strength" label + meter (UX-THEME-4 register, UX-THEME-6 reset step 3). Colour roles only.
class BmPasswordStrength extends StatelessWidget {
  const BmPasswordStrength({required this.password, super.key});

  final String password;

  ({String label, double value, Color color}) _strength(BuildContext context) {
    final c = context.bm;
    if (password.isEmpty) {
      return (label: 'Required', value: 0.05, color: c.textTertiary);
    }
    var score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(password)) score++;
    if (RegExp(r'[a-z]').hasMatch(password)) score++;
    if (RegExp(r'\d').hasMatch(password)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score++;

    if (passwordByteLength(password) > maxPasswordBytes ||
        password.runes.length > maxPasswordChars) {
      return (label: 'Too long', value: 0.2, color: c.danger);
    }
    if (password.length < 8) {
      return (label: 'Too short', value: 0.2, color: c.danger);
    }
    if (score <= 3) return (label: 'Weak', value: 0.4, color: c.danger);
    if (score <= 5) return (label: 'Good', value: 0.7, color: c.amber);
    return (label: 'Strong', value: 1, color: c.success);
  }

  @override
  Widget build(BuildContext context) {
    final s = _strength(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            // R3-3: both labels may shrink at 320 px / 2.0x instead of overflowing.
            Flexible(
                child: Text('Password strength',
                    overflow: TextOverflow.ellipsis,
                    style: context.bmText.caption)),
            const SizedBox(width: 8),
            Text(
              s.label,
              style: TextStyle(
                color: s.color,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: s.value,
            minHeight: 6,
            color: s.color,
            backgroundColor: context.bm.textPrimary.withValues(alpha: 0.1),
          ),
        ),
      ],
    );
  }
}
