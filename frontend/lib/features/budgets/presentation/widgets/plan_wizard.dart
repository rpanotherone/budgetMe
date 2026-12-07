import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/feedback/bm_error_banner.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/progress/bm_step_indicator.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/budgets/application/plan_draft.dart';
import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/budgets/data/plans_repository.dart';
import 'package:spenticals/features/budgets/presentation/widgets/plan_actions.dart';
import 'package:spenticals/features/budgets/presentation/widgets/plan_cards.dart';
import 'package:spenticals/features/categories/application/categories_providers.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:spenticals/features/icons/presentation/widgets/category_visuals.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The wizard steps in order (indices match the [BmStepIndicator]).
const int stepDetails = 0;
const int stepAllocate = 1;
const int stepReview = 2;

/// The create / edit wizard of a plan: Details -> Allocate -> Review (CTO decision A: steps are page state, not
/// routes). The page owns the [draft] and the current [step]; this widget draws the step indicator and the step.
/// Editing an existing plan uses the same wizard, prefilled.
class PlanWizard extends StatelessWidget {
  const PlanWizard({
    required this.draft,
    required this.step,
    required this.group,
    required this.saving,
    required this.onStep,
    required this.onChanged,
    required this.onSave,
    required this.onCancel,
    super.key,
  });

  final PlanDraft draft;
  final int step;
  final Group group;
  final bool saving;

  /// Go to [step] (forward from Continue, backward from Back or the step indicator).
  final ValueChanged<int> onStep;

  /// The draft changed (rebuild the page).
  final VoidCallback onChanged;
  final VoidCallback onSave;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        BmStepIndicator(
          currentStep: step,
          labels: const <String>['Details', 'Allocate', 'Review'],
          tappableSteps: const <int>{stepDetails, stepAllocate},
          onStepTap: saving ? null : onStep,
        ),
        const SizedBox(height: 18),
        if (step == stepDetails)
          _DetailsStep(
            draft: draft,
            group: group,
            onChanged: onChanged,
            onContinue: () => onStep(stepAllocate),
            onCancel: onCancel,
          )
        else if (step == stepAllocate)
          _AllocateStep(
            draft: draft,
            group: group,
            onChanged: onChanged,
            onBack: () => onStep(stepDetails),
            onContinue: () => onStep(stepReview),
          )
        else
          _ReviewStep(
            draft: draft,
            saving: saving,
            onBack: () => onStep(stepAllocate),
            onSave: onSave,
          ),
      ],
    );
  }
}

/// Back (secondary) beside the primary action; stacked when the text is large or the screen narrow so neither label
/// is squeezed.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.primaryLabel,
    required this.onPrimary,
    this.onBack,
    this.loading = false,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback? onBack;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final primary = BmButton(
      label: primaryLabel,
      onPressed: onPrimary,
      loading: loading,
    );
    final lockedPrimary = onPrimary == null && !loading;
    final primaryWidget = Opacity(
      opacity: lockedPrimary ? 0.5 : 1,
      child: Semantics(enabled: !lockedPrimary, child: primary),
    );
    if (onBack == null) return primaryWidget;
    final back = BmButton(
      label: 'Back',
      variant: BmButtonVariant.secondary,
      onPressed: loading ? null : onBack,
    );
    final narrow = MediaQuery.textScalerOf(context).scale(1) > 1.2 ||
        MediaQuery.sizeOf(context).width < 360;
    if (narrow) {
      return Column(
        children: <Widget>[primaryWidget, const SizedBox(height: 8), back],
      );
    }
    return Row(
      children: <Widget>[
        Expanded(child: back),
        const SizedBox(width: 12),
        Expanded(flex: 2, child: primaryWidget),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Step 1: Details
// ---------------------------------------------------------------------------------------------------------------

class _DetailsStep extends ConsumerStatefulWidget {
  const _DetailsStep({
    required this.draft,
    required this.group,
    required this.onChanged,
    required this.onContinue,
    required this.onCancel,
  });

  final PlanDraft draft;
  final Group group;
  final VoidCallback onChanged;
  final VoidCallback onContinue;
  final VoidCallback onCancel;

  @override
  ConsumerState<_DetailsStep> createState() => _DetailsStepState();
}

class _DetailsStepState extends ConsumerState<_DetailsStep> {
  late final TextEditingController _total = TextEditingController(
      text: widget.draft.totalPaise > 0
          ? paiseToInputText(widget.draft.totalPaise)
          : '');
  late final TextEditingController _name =
      TextEditingController(text: widget.draft.name);
  String? _totalError;
  String? _nameError;
  String? _monthError;
  bool _checking = false;

  PlanDraft get _d => widget.draft;

  @override
  void dispose() {
    _total.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final totalError = validatePlanTotalText(_total.text);
    final nameError = validatePlanName(_name.text);
    setState(() {
      _totalError = totalError;
      _nameError = nameError;
    });
    if (totalError != null || nameError != null) return;
    _d
      ..totalPaise = parsePaise(_total.text)!
      ..name = _name.text.trim();
    widget.onChanged();
    // The server allows one active plan per month: look before the user fills the next step.
    if (!_d.exists) {
      setState(() => _checking = true);
      try {
        await ref
            .read(plansRepositoryProvider)
            .current(widget.group.id, month: _d.month);
        if (!mounted) return;
        setState(() {
          _checking = false;
          _monthError =
              'This group already has a plan for this month. Archive it first';
        });
        return;
      } on PlanNotFoundFailure catch (e) {
        if (!e.isNoPlanForMonth) {
          if (!mounted) return;
          setState(() => _checking = false);
          await reportPlanFailure(context, ref, e);
          return;
        }
      } catch (e) {
        if (!mounted) return;
        setState(() => _checking = false);
        await reportPlanFailure(context, ref, e);
        return;
      }
      if (!mounted) return;
      setState(() => _checking = false);
    }
    widget.onContinue();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final canChangeMonth = !_d.exists;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Plan details', style: context.bmText.sectionTitle),
        const SizedBox(height: 10),
        Text('Month', style: context.bmText.label),
        const SizedBox(height: 4),
        if (canChangeMonth)
          PlanMonthSwitcher(
            month: _d.month,
            onChanged: (m) {
              setState(() {
                _d.month = m;
                _monthError = null;
              });
              widget.onChanged();
            },
          )
        else ...<Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(_d.month.label, style: context.bmText.sectionTitle),
          ),
          Text('The month of an existing plan cannot be changed.',
              style: context.bmText.caption),
        ],
        if (_monthError != null) ...<Widget>[
          const SizedBox(height: 8),
          BmErrorBanner(message: _monthError!),
        ],
        const SizedBox(height: 16),
        BmTextField(
          label: 'Total budget',
          hint: 'For example 50000',
          prefixText: '$rupeeSymbol ',
          controller: _total,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            LengthLimitingTextInputFormatter(16),
          ],
          errorText: _totalError,
          onChanged: (_) {
            if (_totalError != null) setState(() => _totalError = null);
          },
        ),
        const SizedBox(height: 16),
        BmTextField(
          label: 'Plan name (optional)',
          hint: '${_d.month.label} budget',
          controller: _name,
          errorText: _nameError,
          onChanged: (_) {
            if (_nameError != null) setState(() => _nameError = null);
          },
        ),
        const SizedBox(height: 6),
        Text('Leave the name empty to use "${_d.month.label} budget".',
            style: TextStyle(
                color: c.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 24),
        BmButton(
          label: 'Continue',
          loading: _checking,
          onPressed: _continue,
        ),
        const SizedBox(height: 8),
        BmButton(
          label: 'Cancel',
          variant: BmButtonVariant.ghost,
          onPressed: _checking ? null : widget.onCancel,
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Step 2: Allocate
// ---------------------------------------------------------------------------------------------------------------

class _AllocateStep extends ConsumerWidget {
  const _AllocateStep({
    required this.draft,
    required this.group,
    required this.onChanged,
    required this.onBack,
    required this.onContinue,
  });

  final PlanDraft draft;
  final Group group;
  final VoidCallback onChanged;
  final VoidCallback onBack;
  final VoidCallback onContinue;

  Future<void> _edit(BuildContext context, int index) async {
    final a = draft.allocations[index];
    final result = await showAllocationEditor(
      context,
      name: a.name,
      amountPaise: a.amountPaise,
      threshold: a.threshold,
      canRemove: true,
    );
    if (result == null) return;
    if (result.remove) {
      draft.allocations.removeAt(index);
    } else {
      draft.allocations[index] = a.copyWith(
          amountPaise: result.amountPaise, threshold: result.threshold);
    }
    onChanged();
  }

  Future<void> _add(BuildContext context) async {
    final picked = await showCategoryPicker(context,
        groupId: group.id, current: draft.allocations);
    if (picked == null || !context.mounted) return;
    final result = await showAllocationEditor(
      context,
      name: picked.name,
      amountPaise: null,
      threshold: defaultAlertThreshold,
      canRemove: false,
    );
    if (result == null || result.remove) return;
    draft.allocations.add(DraftAllocation.fromCategory(picked,
        amountPaise: result.amountPaise, threshold: result.threshold));
    onChanged();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allocations = draft.allocations;
    final over = draft.over;
    final blocked = over || allocations.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PlanEnvelopeCard(
          monthLabel: draft.month.label,
          allocatedPaise: draft.allocatedPaise,
          totalPaise: draft.totalPaise,
        ),
        const SizedBox(height: 12),
        UnallocatedCard(unallocatedPaise: draft.unallocatedPaise),
        const SizedBox(height: 18),
        Text('Category allocations', style: context.bmText.sectionTitle),
        const SizedBox(height: 10),
        if (allocations.isEmpty)
          BmCard(
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: <Widget>[
                  Icon(Icons.pie_chart_outline_rounded,
                      color: context.bm.accentText, size: 32),
                  const SizedBox(height: 8),
                  Text('No categories yet',
                      textAlign: TextAlign.center,
                      style: context.bmText.sectionTitle),
                  const SizedBox(height: 4),
                  Text(
                    'Add categories to split your ${formatPaise(draft.totalPaise)} envelope.',
                    textAlign: TextAlign.center,
                    style: context.bmText.caption,
                  ),
                  const SizedBox(height: 12),
                  AddCategoryButton(onTap: () => _add(context)),
                ],
              ),
            ),
          )
        else ...<Widget>[
          BmCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                for (var i = 0; i < allocations.length; i++)
                  AllocationLine(
                    name: allocations[i].name,
                    icon: allocations[i].icon,
                    color: allocations[i].color,
                    spentPaise: allocations[i].spentPaise,
                    allocatedPaise: allocations[i].amountPaise,
                    threshold: allocations[i].threshold,
                    state: budgetStatusFor(
                      spentPaise: allocations[i].spentPaise,
                      allocatedPaise: allocations[i].amountPaise,
                      thresholdPct: allocations[i].threshold,
                    ),
                    last: i == allocations.length - 1,
                    onTap: () => _edit(context, i),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AddCategoryButton(onTap: () => _add(context)),
          const SizedBox(height: 12),
          const ThresholdNote(),
        ],
        if (over) ...<Widget>[
          const SizedBox(height: 12),
          BmErrorBanner(
            message:
                'Allocations exceed the total envelope by ${formatPaise(-draft.unallocatedPaise)}. Reduce a category to continue.',
          ),
        ],
        const SizedBox(height: 20),
        _Footer(
          primaryLabel: 'Continue to Review',
          onPrimary: blocked ? null : onContinue,
          onBack: onBack,
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Step 3: Review
// ---------------------------------------------------------------------------------------------------------------

class _ReviewStep extends StatelessWidget {
  const _ReviewStep({
    required this.draft,
    required this.saving,
    required this.onBack,
    required this.onSave,
  });

  final PlanDraft draft;
  final bool saving;
  final VoidCallback onBack;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final name = draft.name.trim().isEmpty
        ? '${draft.month.label} budget'
        : draft.name.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PlanEnvelopeCard(
          monthLabel: draft.month.label,
          allocatedPaise: draft.allocatedPaise,
          totalPaise: draft.totalPaise,
          planName: name,
        ),
        const SizedBox(height: 12),
        UnallocatedCard(unallocatedPaise: draft.unallocatedPaise),
        const SizedBox(height: 18),
        Text('Review', style: context.bmText.sectionTitle),
        const SizedBox(height: 10),
        BmCard(
          child: Column(
            children: <Widget>[
              for (var i = 0; i < draft.allocations.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: 16),
                _ReviewRow(allocation: draft.allocations[i]),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text('The vertical tick on each bar marks the alert threshold.',
            style: context.bmText.caption),
        const SizedBox(height: 6),
        Text(
          'Saving replaces the allocations of ${draft.month.label} in one step: all of them are saved, or none.',
          style: TextStyle(color: c.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 20),
        _Footer(
          primaryLabel: 'Save plan',
          loading: saving,
          onPrimary: onSave,
          onBack: onBack,
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

/// Review row: spent / allocation, 8 px bar on `field` (success under the threshold, amber at or past it, danger over
/// 100%), a 2 px tick at the alert threshold, status text and progressbar semantics.
class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.allocation});

  final DraftAllocation allocation;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final spent = allocation.spentPaise;
    final amount = allocation.amountPaise;
    final fraction = amount <= 0 ? 0.0 : spent / amount;
    final percent = percentOf(spent, amount);
    final state = budgetStatusFor(
        spentPaise: spent,
        allocatedPaise: amount,
        thresholdPct: allocation.threshold);
    final over = state == BudgetStatus.over;
    final atThreshold = state == BudgetStatus.nearing;
    final fill = over ? c.danger : (atThreshold ? c.amber : c.success);
    final statusColor =
        over ? c.dangerText : (atThreshold ? c.amberText : c.successText);
    final status = over
        ? 'Over by ${formatPaise(spent - amount)}'
        : (atThreshold
            ? '$percent% used | alert at ${allocation.threshold}% reached'
            : '$percent% used');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            CategoryGlyph(
                icon: allocation.icon, color: allocation.color, size: 28),
            const SizedBox(width: 8),
            Expanded(
              child: Text(allocation.name,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  )),
            ),
            Text.rich(
              TextSpan(
                text: formatPaise(spent),
                children: <InlineSpan>[
                  TextSpan(
                    text: ' / ${formatPaise(amount)}',
                    style: context.bmText.caption,
                  ),
                ],
              ),
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Semantics(
          label: '${allocation.name} budget used, $percent percent'
              '${over ? ', over budget' : ''}',
          value: fraction.clamp(0, 1).toStringAsFixed(2),
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, box) {
                final tickX = box.maxWidth * (allocation.threshold / 100);
                return SizedBox(
                  height: 8,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: fraction.clamp(0, 1).toDouble(),
                          minHeight: 8,
                          color: fill,
                          backgroundColor: c.field,
                        ),
                      ),
                      Positioned(
                        left: tickX - 1,
                        top: -3,
                        bottom: -3,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: c.textSecondary,
                            borderRadius: BorderRadius.circular(1),
                          ),
                          child: const SizedBox(width: 2),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(status,
            style: TextStyle(
              color: statusColor,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            )),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Allocation editor sheet and category picker
// ---------------------------------------------------------------------------------------------------------------

/// What the allocation editor returns: a new amount and threshold, or a request to remove the line.
class AllocationEdit {
  const AllocationEdit.save(this.amountPaise, this.threshold) : remove = false;
  const AllocationEdit.remove()
      : amountPaise = 0,
        threshold = defaultAlertThreshold,
        remove = true;

  final int amountPaise;
  final int threshold;
  final bool remove;
}

/// Opens the allocation editor (UX-THEME-10: amount, alert threshold 75 / 80 / 90, Save) over the page. Returns null
/// when dismissed. [amountPaise] null = a new line (empty field).
Future<AllocationEdit?> showAllocationEditor(
  BuildContext context, {
  required String name,
  required int? amountPaise,
  required int threshold,
  required bool canRemove,
}) {
  return showModalBottomSheet<AllocationEdit>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.bm.surfaceHigh,
    barrierColor: context.bm.scrim,
    constraints: const BoxConstraints(maxWidth: 480),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => _AllocationEditor(
      name: name,
      amountPaise: amountPaise,
      threshold: threshold,
      canRemove: canRemove,
    ),
  );
}

class _AllocationEditor extends StatefulWidget {
  const _AllocationEditor({
    required this.name,
    required this.amountPaise,
    required this.threshold,
    required this.canRemove,
  });

  final String name;
  final int? amountPaise;
  final int threshold;
  final bool canRemove;

  @override
  State<_AllocationEditor> createState() => _AllocationEditorState();
}

class _AllocationEditorState extends State<_AllocationEditor> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.amountPaise == null || widget.amountPaise! <= 0
        ? ''
        : paiseToInputText(widget.amountPaise!),
  );
  late int _threshold = widget.threshold;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final error = validateAllocationText(_amount.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context)
        .pop(AllocationEdit.save(parsePaise(_amount.text)!, _threshold));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: '${widget.name} allocation',
      explicitChildNodes: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 16, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text('${widget.name} allocation',
                          style: context.bmText.pageTitle),
                    ),
                  ),
                  BmIconAction(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Amount', style: context.bmText.label),
              const SizedBox(height: 6),
              TextField(
                controller: _amount,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  LengthLimitingTextInputFormatter(16),
                ],
                style: TextStyle(color: c.textPrimary, fontSize: 18),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: InputDecoration(
                  labelText: 'Amount in rupees',
                  floatingLabelBehavior: FloatingLabelBehavior.never,
                  prefixText: '$rupeeSymbol ',
                  errorText: _error,
                  errorStyle: TextStyle(color: c.dangerText, fontSize: 12),
                ),
              ),
              const SizedBox(height: 16),
              Text('Alert at', style: context.bmText.label),
              const SizedBox(height: 6),
              Semantics(
                container: true,
                label: 'Alert at',
                child: Row(
                  children: <Widget>[
                    for (final t in budgetAlertThresholds) ...<Widget>[
                      Expanded(
                          child: _ThresholdChoice(
                        value: t,
                        selected: t == _threshold,
                        onTap: () => setState(() => _threshold = t),
                      )),
                      if (t != budgetAlertThresholds.last)
                        const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              BmButton(label: 'Save', onPressed: _save),
              if (widget.canRemove) ...<Widget>[
                const SizedBox(height: 8),
                BmButton(
                  label: 'Remove from plan',
                  variant: BmButtonVariant.danger,
                  onPressed: () =>
                      Navigator.of(context).pop(const AllocationEdit.remove()),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ThresholdChoice extends StatelessWidget {
  const _ThresholdChoice({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      child: BmTap(
        label: '$value%',
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? c.cardHigh : c.field,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(
              color: selected ? c.accentText : c.borderStrong,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (selected) ...<Widget>[
                Icon(Icons.check_rounded, size: 16, color: c.accentText),
                const SizedBox(width: 4),
              ],
              Text('$value%',
                  style: TextStyle(
                    color: selected ? c.textPrimary : c.textSecondary,
                    fontWeight: FontWeight.w800,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the picker of expense categories of [groupId] (the Categories API: hidden and archived ones are not offered).
/// Categories already in the plan are left out; a category that overlaps one already in the plan (its parent or one
/// of its sub-categories) is shown with the reason and answers with the server sentence when tapped. Returns the
/// chosen category or null.
Future<Category?> showCategoryPicker(
  BuildContext context, {
  required String groupId,
  required List<DraftAllocation> current,
}) {
  return showModalBottomSheet<Category>(
    context: context,
    backgroundColor: context.bm.surfaceHigh,
    barrierColor: context.bm.scrim,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (_) => _CategoryPicker(groupId: groupId, current: current),
  );
}

class _CategoryPicker extends ConsumerWidget {
  const _CategoryPicker({required this.groupId, required this.current});

  final String groupId;
  final List<DraftAllocation> current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = CategoriesQuery(groupId: groupId, type: CategoryType.expense);
    final list = ref.watch(categoryListProvider(query));
    final used = current.map((a) => a.categoryId).toSet();
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'Add category',
      explicitChildNodes: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Semantics(
              header: true,
              child: Text('Add category', style: context.bmText.pageTitle),
            ),
          ),
          Flexible(
            child: list.when(
              skipError: true,
              loading: () => const SizedBox(
                height: 200,
                child: BmLoading(rows: 3, label: 'Loading categories'),
              ),
              error: (e, _) => SizedBox(
                height: 240,
                child: BmErrorState(
                  message: apiErrorMessage(e),
                  onRetry: () => ref.invalidate(categoryListProvider),
                ),
              ),
              data: (cats) {
                final rows = <(Category, bool)>[];
                for (final top in cats.ofType(CategoryType.expense)) {
                  if (!used.contains(top.id)) rows.add((top, false));
                  for (final k in top.children) {
                    if (!used.contains(k.id)) rows.add((k, true));
                  }
                }
                if (rows.isEmpty) {
                  return const SizedBox(
                    height: 240,
                    child: BmEmptyState(
                      title: 'Every category is already in this plan',
                      icon: Icons.category_rounded,
                    ),
                  );
                }
                return ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  children: <Widget>[
                    for (final (c, isChild) in rows)
                      _PickerRow(
                        category: c,
                        indented: isChild,
                        conflict: overlapMessage(c, current),
                        parentName: isChild ? cats.parentNameOf(c) : null,
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.category,
    required this.indented,
    required this.conflict,
    required this.parentName,
  });

  final Category category;
  final bool indented;
  final String? conflict;
  final String? parentName;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final reason = conflict == null
        ? null
        : (category.isTopLevel
            ? 'Overlaps with a sub-category already in the plan'
            : 'Already covered by its category in the plan');
    final subtitle = reason ?? (parentName == null ? null : 'In $parentName');
    return BmTap(
      label: subtitle == null ? category.name : '${category.name}, $subtitle',
      onTap: () {
        if (conflict == null) {
          Navigator.of(context).pop(category);
        } else {
          showGroupProblem(context,
              title: 'Cannot add this category', message: conflict!);
        }
      },
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: EdgeInsets.fromLTRB(indented ? 36 : 8, 6, 8, 6),
          child: Row(
            children: <Widget>[
              CategoryGlyph(
                  icon: category.icon, color: category.color, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(category.name,
                        style: TextStyle(
                          color: conflict == null
                              ? c.textPrimary
                              : c.textSecondary,
                          fontWeight: FontWeight.w700,
                        )),
                    if (subtitle != null)
                      Text(subtitle,
                          style: TextStyle(
                            color: conflict == null
                                ? c.textSecondary
                                : c.amberText,
                            fontSize: 12,
                          )),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
