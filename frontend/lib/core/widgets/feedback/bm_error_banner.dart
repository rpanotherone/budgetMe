import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/widgets/feedback/bm_alert.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';

/// Form-level error banner (danger 12% fill, 35% border, dangerText, icon). A live region, so a screen reader
/// announces it when it appears (FE-054).
class BmErrorBanner extends StatelessWidget {
  const BmErrorBanner({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return BmAlert(
      message: message,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.danger.withValues(alpha: 0.12),
          border: Border.all(color: c.danger.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.error_outline_rounded, color: c.dangerText, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: c.dangerText,
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
