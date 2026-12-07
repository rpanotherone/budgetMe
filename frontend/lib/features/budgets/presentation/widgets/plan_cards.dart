import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_dashed_box.dart';
import 'package:spenticals/core/widgets/v2/bm_rows.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/icons/presentation/widgets/category_visuals.dart';
import 'package:flutter/material.dart';

/// The v2 header card (design/v2/Budget): "N% allocated" headline, bar and the total. With [spentPaise] it adds the
/// month's spending line, coloured by the plan [status].
class PlanEnvelopeCard extends StatelessWidget {
  const PlanEnvelopeCard({
    required this.monthLabel,
    required this.allocatedPaise,
    required this.totalPaise,
    this.planName,
    this.spentPaise,
    this.spentPercent,
    this.status,
    this.onEdit,
    super.key,
  });

  final String monthLabel;
  final int allocatedPaise;
  final int totalPaise;

  /// Shown under the headline when it is not the default "MONTH budget" name.
  final String? planName;
  final int? spentPaise;
  final int? spentPercent;
  final BudgetStatus? status;

  /// Edit pencil (ADMIN, EDITOR); null hides it.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final pct = percentOf(allocatedPaise, totalPaise);
    final over = allocatedPaise > totalPaise;
    final fraction =
        totalPaise <= 0 ? 0.0 : allocatedPaise / totalPaise; // bar only
    final spentColor = switch (status) {
      BudgetStatus.over => c.dangerText,
      BudgetStatus.nearing => c.amberText,
      _ => c.textSecondary,
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.brandContainer,
        border: Border.all(color: c.brandContainerBorder),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '$monthLabel | Monthly Budget',
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onEdit != null)
                BmIconAction(
                  icon: Icons.edit_rounded,
                  tooltip: 'Edit plan',
                  color: c.accentText,
                  onPressed: onEdit,
                ),
            ],
          ),
          Text(
            '$pct% allocated',
            style: TextStyle(
              color: over ? c.dangerText : c.textPrimary,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: fraction.clamp(0, 1).toDouble(),
              minHeight: 8,
              color: over ? c.danger : c.brand,
              backgroundColor: c.field,
              semanticsLabel: '$pct percent allocated',
            ),
          ),
          const SizedBox(height: 10),
          Text('Total envelope: ${formatPaise(totalPaise)}',
              style: TextStyle(color: c.textSecondary, fontSize: 12)),
          if (spentPaise != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'Spent ${formatPaise(spentPaise!)}'
              '${spentPercent == null ? '' : ' ($spentPercent% of the total)'}'
              '${status == BudgetStatus.over ? ' | Over budget' : (status == BudgetStatus.nearing ? ' | Nearing the limit' : '')}',
              style: TextStyle(
                color: spentColor,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (planName != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(planName!,
                style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500)),
          ],
        ],
      ),
    );
  }
}

/// Unallocated line: label and colour follow the state (amberText default, successText when zero, dangerText over).
class UnallocatedCard extends StatelessWidget {
  const UnallocatedCard({required this.unallocatedPaise, super.key});

  final int unallocatedPaise;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final over = unallocatedPaise < 0;
    final done = unallocatedPaise == 0;
    final label = over
        ? 'Over-allocated by ${formatPaise(-unallocatedPaise)}'
        : (done ? 'Everything is allocated' : 'Unallocated');
    final color = over ? c.dangerText : (done ? c.successText : c.amberText);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Text(label,
                  style: context.bmText.body.copyWith(color: color)),
            ),
            const SizedBox(width: 12),
            Text(
              formatPaise(unallocatedPaise),
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Previous / next month with the month name between (48 px targets, disabled at the ends of the API's range).
class PlanMonthSwitcher extends StatelessWidget {
  const PlanMonthSwitcher({
    required this.month,
    required this.onChanged,
    super.key,
  });

  final PlanMonth month;
  final ValueChanged<PlanMonth> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        BmIconAction(
          icon: Icons.chevron_left_rounded,
          tooltip: 'Previous month',
          onPressed: month.hasPrevious ? () => onChanged(month.previous) : null,
        ),
        Expanded(
          child: Semantics(
            liveRegion: true,
            label: 'Showing ${month.label}',
            excludeSemantics: true,
            child: Text(
              month.label,
              textAlign: TextAlign.center,
              style: context.bmText.sectionTitle,
            ),
          ),
        ),
        BmIconAction(
          icon: Icons.chevron_right_rounded,
          tooltip: 'Next month',
          onPressed: month.hasNext ? () => onChanged(month.next) : null,
        ),
      ],
    );
  }
}

/// Dashed "Add category" tile (UX-THEME-10).
class AddCategoryButton extends StatelessWidget {
  const AddCategoryButton({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return BmTap(
      label: 'Add category',
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        width: double.infinity,
        child: BmDashedBox(
          color: c.borderStrong,
          radius: AppRadius.md,
          minHeight: 48,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.add_rounded, color: c.accentText, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Add category',
                  style: TextStyle(
                    color: c.accentText,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Amber note about the alert threshold.
class ThresholdNote extends StatelessWidget {
  const ThresholdNote({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.amber.withValues(alpha: 0.12),
        border: Border.all(color: c.amber.withValues(alpha: 0.25)),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(Icons.info_outline_rounded, color: c.amberText, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Alert threshold triggers a notification when spending reaches that percent of your allocation.',
                style: TextStyle(
                    color: c.textSecondary, fontSize: 12, height: 1.45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One allocation line: category tile, the envelope row (spent / cap, bar coloured by [state]) and a status line
/// that does not rely on colour alone. [onTap] makes it an "Edit ... allocation" button (wizard); null = read only.
class AllocationLine extends StatelessWidget {
  const AllocationLine({
    required this.name,
    required this.icon,
    required this.color,
    required this.spentPaise,
    required this.allocatedPaise,
    required this.threshold,
    required this.state,
    required this.last,
    this.onTap,
    super.key,
  });

  final String name;
  final String? icon;
  final String? color;
  final int spentPaise;
  final int allocatedPaise;
  final int threshold;
  final BudgetStatus state;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final progress = allocatedPaise <= 0 ? 0.0 : spentPaise / allocatedPaise;
    final envelopeState = switch (state) {
      BudgetStatus.ok => BmEnvelopeState.ok,
      BudgetStatus.nearing => BmEnvelopeState.nearing,
      BudgetStatus.over => BmEnvelopeState.over,
    };
    final (String status, Color statusColor) = switch (state) {
      BudgetStatus.over => (
          'Over by ${formatPaise(spentPaise - allocatedPaise)} | alert at $threshold%',
          c.dangerText
        ),
      BudgetStatus.nearing => (
          'Nearing the limit | alert at $threshold%',
          c.amberText
        ),
      BudgetStatus.ok => ('Alert at $threshold%', c.textSecondary),
    };
    final row = SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: c.border)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: <Widget>[
              CategoryGlyph(icon: icon, color: color, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    BmEnvelopeRow(
                      name: name,
                      spentLabel: formatPaise(spentPaise),
                      limitLabel: formatPaise(allocatedPaise),
                      progress: progress,
                      state: envelopeState,
                      color: categoryColorOrNeutral(context, color),
                    ),
                    Text(status,
                        style: TextStyle(
                            color: statusColor,
                            fontSize: 11,
                            fontWeight: state == BudgetStatus.ok
                                ? FontWeight.w400
                                : FontWeight.w700)),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return row;
    return BmTap(
      label:
          'Edit $name allocation, ${formatPaise(allocatedPaise)}, alert at $threshold%',
      onTap: onTap,
      borderRadius: BorderRadius.zero,
      child: row,
    );
  }
}
