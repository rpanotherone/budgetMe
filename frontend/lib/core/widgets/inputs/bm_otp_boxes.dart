import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/app_radius.dart';
import 'package:flutter/material.dart';

class BmOtpBoxes extends StatelessWidget {
  const BmOtpBoxes({
    required this.values,
    this.activeIndex,
    this.hasError = false,
    this.semanticLabels,
    super.key,
  });

  final List<String> values;
  final int? activeIndex;

  /// Danger border on every box (wrong or expired code).
  final bool hasError;

  /// Optional per-box accessible names, for example "Digit 1 of 6".
  final List<String>? semanticLabels;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      // 42 dp boxes normally; narrower on very small screens so six boxes always fit.
      final gaps = 8.0 * (values.length - 1);
      final boxWidth = constraints.maxWidth.isFinite
          ? ((constraints.maxWidth - gaps) / values.length).clamp(28.0, 42.0)
          : 42.0;
      return _row(context, boxWidth);
    });
  }

  Widget _row(BuildContext context, double boxWidth) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List<Widget>.generate(values.length, (int index) {
        final bool isFilled = values[index].isNotEmpty;
        final bool isActive = activeIndex == index;
        return Padding(
          padding: EdgeInsets.only(right: index == values.length - 1 ? 0 : 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isFilled || isActive
                  ? context.bm.brand.withValues(alpha: 0.2)
                  : context.bm.field,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(
                color: hasError
                    ? context.bm.danger
                    : isActive
                        ? context.bm.amber
                        : isFilled
                            ? context.bm.brand
                            : context.bm.borderStrong,
              ),
            ),
            child: Semantics(
              label: semanticLabels?[index],
              value: semanticLabels == null
                  ? null
                  : (values[index].isEmpty ? 'empty' : values[index]),
              child: SizedBox(
                width: boxWidth,
                height: 48,
                child: Center(
                  child: Text(
                    values[index],
                    style: TextStyle(
                      color: context.bm.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
