import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';

class BmStepIndicator extends StatelessWidget {
  const BmStepIndicator({
    required this.currentStep,
    required this.labels,
    this.onStepTap,
    this.tappableSteps = const <int>{},
    super.key,
  });

  /// Called with the step index when a completed step in [tappableSteps] is tapped.
  final ValueChanged<int>? onStepTap;
  final Set<int> tappableSteps;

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
                      ? context.bm.brand
                      : context.bm.textPrimary.withValues(alpha: 0.1),
                ),
              );
            }
            final int stepIndex = index ~/ 2;
            final bool isActive = stepIndex <= currentStep;
            final circle = CircleAvatar(
              radius: 13,
              backgroundColor: isActive
                  ? context.bm.brand
                  : context.bm.textPrimary.withValues(alpha: 0.1),
              // The step labels below carry the meaning; the digit is decorative for screen readers.
              child: ExcludeSemantics(
                  child: Text(
                '${stepIndex + 1}',
                style: TextStyle(
                  color:
                      isActive ? context.bm.onBrand : context.bm.textTertiary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              )),
            );
            if (onStepTap == null ||
                !tappableSteps.contains(stepIndex) ||
                stepIndex >= currentStep) {
              return circle;
            }
            return Semantics(
              button: true,
              label: 'Step ${stepIndex + 1}, ${labels[stepIndex]}',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onStepTap!(stepIndex),
                child: Padding(
                    padding: const EdgeInsets.all(11), child: circle),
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
                // R4-1: labels share the width and ellipsize at small widths / large text.
                (entry) => Flexible(
                    child: Text(
                  entry.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: entry.key == 0
                      ? TextAlign.start
                      : (entry.key == labels.length - 1
                          ? TextAlign.end
                          : TextAlign.center),
                  style: TextStyle(
                    color: entry.key == currentStep
                        ? context.bm.accentText
                        : context.bm.textSecondary,
                    // R3-4: 11 px bold for 4.5:1 once anti-aliased.
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                )),
              )
              .toList(),
        ),
      ],
    );
  }
}
