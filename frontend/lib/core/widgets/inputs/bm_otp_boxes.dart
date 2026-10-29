import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:flutter/material.dart';

class BmOtpBoxes extends StatelessWidget {
  const BmOtpBoxes({
    required this.values,
    this.activeIndex,
    super.key,
  });

  final List<String> values;
  final int? activeIndex;

  @override
  Widget build(BuildContext context) {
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
                color: isActive
                    ? context.bm.amber
                    : isFilled
                        ? context.bm.brand
                        : context.bm.borderStrong,
              ),
            ),
            child: SizedBox(
              width: 42,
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
        );
      }),
    );
  }
}
