import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/budgets/presentation/widgets/plan_cards.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Budget tab for one month: month switcher, the plan of that month from the API (header card, unallocated,
/// envelope rows with spent / cap) or the empty state with Create plan (and Copy from last month). VIEWER sees the
/// plan but no actions.
class PlanView extends StatelessWidget {
  const PlanView({
    required this.group,
    required this.month,
    required this.summary,
    required this.previousExists,
    required this.busy,
    required this.onMonthChanged,
    required this.onCreate,
    required this.onCopy,
    required this.onEdit,
    required this.onRetry,
    required this.onRefresh,
    super.key,
  });

  final Group group;
  final PlanMonth month;
  final AsyncValue<PlanSummary?> summary;

  /// The previous month has an active plan (enables "Copy from last month").
  final bool previousExists;

  /// A write is running (copy): the actions are disabled.
  final bool busy;
  final ValueChanged<PlanMonth> onMonthChanged;
  final VoidCallback onCreate;
  final VoidCallback onCopy;
  final ValueChanged<PlanSummary> onEdit;
  final VoidCallback onRetry;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final canWrite = group.canEditCategories;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          PlanMonthSwitcher(month: month, onChanged: onMonthChanged),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '${group.name} | ${group.myRole.label}',
              textAlign: TextAlign.center,
              style: context.bmText.caption,
            ),
          ),
          ..._body(context, canWrite),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context, bool canWrite) {
    return summary.when(
      skipError: true,
      loading: () => const <Widget>[
        SizedBox(
          height: 360,
          child: BmLoading(rows: 4, label: 'Loading budget'),
        ),
      ],
      error: (error, _) {
        final gone = error is PlanNotFoundFailure && error.isGroupMissing;
        return <Widget>[
          SizedBox(
            height: 360,
            child: BmErrorState(
              message: gone
                  ? 'That group is no longer available to you.'
                  : apiErrorMessage(error),
              onRetry: onRetry,
            ),
          ),
        ];
      },
      data: (s) =>
          s == null ? _empty(context, canWrite) : _plan(context, s, canWrite),
    );
  }

  List<Widget> _empty(BuildContext context, bool canWrite) {
    return <Widget>[
      const SizedBox(height: 24),
      BmEmptyState(
        title: 'No plan for this month',
        message: canWrite
            ? 'Create a plan to split ${month.label} across your categories.'
            : 'Ask an admin or editor of this group to create one.',
        icon: Icons.pie_chart_outline_rounded,
      ),
      if (canWrite) ...<Widget>[
        const SizedBox(height: 8),
        BmButton(
          label: 'Create plan',
          icon: Icons.add_rounded,
          onPressed: busy ? null : onCreate,
        ),
        if (previousExists) ...<Widget>[
          const SizedBox(height: 8),
          BmButton(
            label: 'Copy from last month',
            icon: Icons.copy_rounded,
            variant: BmButtonVariant.secondary,
            loading: busy,
            onPressed: busy ? null : onCopy,
          ),
        ],
      ],
    ];
  }

  List<Widget> _plan(BuildContext context, PlanSummary s, bool canWrite) {
    final c = context.bm;
    final defaultName = '${s.plan.month.label} budget';
    return <Widget>[
      PlanEnvelopeCard(
        monthLabel: s.plan.month.label,
        allocatedPaise: s.allocatedPaise,
        totalPaise: s.totalPaise,
        planName: s.plan.name == defaultName ? null : s.plan.name,
        spentPaise: s.spentPaise,
        spentPercent: s.spentPercent,
        status: s.status,
        onEdit: canWrite ? () => onEdit(s) : null,
      ),
      const SizedBox(height: 12),
      UnallocatedCard(unallocatedPaise: s.unallocatedPaise),
      const SizedBox(height: 18),
      Text('Category allocations', style: context.bmText.sectionTitle),
      const SizedBox(height: 10),
      if (s.categories.isEmpty)
        BmCard(
          child: SizedBox(
            width: double.infinity,
            child: Column(
              children: <Widget>[
                Icon(Icons.pie_chart_outline_rounded,
                    color: c.accentText, size: 32),
                const SizedBox(height: 8),
                Text('No categories yet',
                    textAlign: TextAlign.center,
                    style: context.bmText.sectionTitle),
                const SizedBox(height: 4),
                Text(
                  canWrite
                      ? 'Edit the plan to split ${formatPaise(s.totalPaise)} across categories.'
                      : 'Nothing has been allocated for this month yet.',
                  textAlign: TextAlign.center,
                  style: context.bmText.caption,
                ),
              ],
            ),
          ),
        )
      else
        BmCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              for (var i = 0; i < s.categories.length; i++)
                AllocationLine(
                  name: s.categories[i].categoryName,
                  icon: s.categories[i].categoryIcon,
                  color: s.categories[i].categoryColor,
                  spentPaise: s.categories[i].spentPaise,
                  allocatedPaise: s.categories[i].allocatedPaise,
                  threshold: s.categories[i].alertThresholdPct,
                  state: s.categories[i].status,
                  last: i == s.categories.length - 1,
                ),
            ],
          ),
        ),
      if (s.spentOutsideAllocationsPaise > 0) ...<Widget>[
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: Text('Spent outside these categories',
                  style: context.bmText.body),
            ),
            const SizedBox(width: 12),
            Text(
              formatPaise(s.spentOutsideAllocationsPaise),
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      if (canWrite)
        BmButton(
          label: 'Edit plan',
          icon: Icons.edit_rounded,
          variant: BmButtonVariant.secondary,
          onPressed: busy ? null : () => onEdit(s),
        )
      else
        Text(
          'You can view this plan. Admins and editors can change it.',
          textAlign: TextAlign.center,
          style: context.bmText.caption,
        ),
      const SizedBox(height: 20),
    ];
  }
}
