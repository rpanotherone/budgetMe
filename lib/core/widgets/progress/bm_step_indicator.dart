import 'package:budgetme/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

class BmStepIndicator extends StatelessWidget {
  const BmStepIndicator({
    required this.currentStep,
    required this.labels,
    super.key,
  });

  final int currentStep;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Row(
          children: List<Widget>.generate(labels.length * 2 - 1, (int index) {
            if (index.isOdd) {
              final int step = index ~/ 2;
              return Expanded(
                child: Container(
                  height: 2,
                  color: step < currentStep
                      ? AppColors.brand
                      : AppColors.textPrimary.withValues(alpha: 0.1),
                ),
              );
            }
            final int stepIndex = index ~/ 2;
            final bool isActive = stepIndex <= currentStep;
            return CircleAvatar(
              radius: 13,
              backgroundColor: isActive
                  ? AppColors.brand
                  : AppColors.textPrimary.withValues(alpha: 0.1),
              child: Text(
                '${stepIndex + 1}',
                style: TextStyle(
                  color: isActive ? Colors.white : AppColors.textTertiary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: labels
              .asMap()
              .entries
              .map(
                (entry) => Text(
                  entry.value,
                  style: TextStyle(
                    color: entry.key == currentStep
                        ? AppColors.lavender
                        : AppColors.textTertiary,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}
