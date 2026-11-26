import 'package:budgetme/core/widgets/v2/bm_rows.dart';
import 'package:budgetme/core/formatting/money.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_dashed_box.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/feedback/bm_error_banner.dart';
import 'package:budgetme/core/widgets/layout/bm_page.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:budgetme/core/widgets/progress/bm_step_indicator.dart';
import 'package:budgetme/features/categories/data/mock_categories.dart';
import 'package:budgetme/features/transactions/data/expense_validation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Alert thresholds offered for an allocation (UX-THEME-10, CTO round 5): 75 / 80 / 90, default 80.
const List<int> budgetAlertThresholds = <int>[75, 80, 90];
const int defaultAlertThreshold = 80;

/// MOCK monthly envelope (module 3/4 will provide real plans).
const double mockEnvelope = 60000;

/// One category line of the plan being edited (local state until the budgets module exists).
class PlanAllocation {
  const PlanAllocation({
    required this.category,
    required this.amount,
    this.threshold = defaultAlertThreshold,
  });

  final MockCategory category;
  final double amount;
  final int threshold;

  PlanAllocation copyWith({double? amount, int? threshold}) => PlanAllocation(
        category: category,
        amount: amount ?? this.amount,
        threshold: threshold ?? this.threshold,
      );
}

MockCategory _cat(String id) => mockCategories.firstWhere((c) => c.id == id);

List<PlanAllocation> initialAllocations() => <PlanAllocation>[
      PlanAllocation(category: _cat('dining'), amount: 10000),
      PlanAllocation(category: _cat('groceries'), amount: 10000),
      PlanAllocation(category: _cat('transport'), amount: 8500, threshold: 75),
      PlanAllocation(category: _cat('utilities'), amount: 10000, threshold: 90),
    ];

/// MOCK month-to-date spend per category for the Review step.
const Map<String, double> _mockSpent = <String, double>{
  'dining': 9200,
  'groceries': 6500,
  'transport': 8900,
  'utilities': 4000,
};

class BudgetPlanPage extends ConsumerStatefulWidget {
  const BudgetPlanPage({
    this.initial,
    this.reviewing = false,
    super.key,
  });

  /// Starting allocations (tests and previews); defaults to the mock plan.
  final List<PlanAllocation>? initial;
  final bool reviewing;

  @override
  ConsumerState<BudgetPlanPage> createState() => _BudgetPlanPageState();
}

class _BudgetPlanPageState extends ConsumerState<BudgetPlanPage> {
  late final List<PlanAllocation> _allocations =
      List<PlanAllocation>.of(widget.initial ?? initialAllocations());
  late bool _review = widget.reviewing;

  @override
  void didUpdateWidget(BudgetPlanPage old) {
    super.didUpdateWidget(old);
    // The step lives in the URL (?step=review) so browser history steps back to Allocate; the allocations stay
    // in this State because /budget-plan keeps the same page identity.
    if (old.reviewing != widget.reviewing) _review = widget.reviewing;
  }

  void _setReview(bool review) {
    setState(() => _review = review);
    // Mirror the step into history so browser Back pops Review -> Allocate (web bypasses PopScope).
    final router = GoRouter.maybeOf(context);
    router?.go(review ? '/budget-plan?step=review' : '/budget-plan');
  }

  double get _allocated => _allocations.fold(0, (a, e) => a + e.amount);
  double get _unallocated => mockEnvelope - _allocated;
  bool get _over => _unallocated < 0;

  Future<void> _edit(int index) async {
    final result = await showModalBottomSheet<PlanAllocation>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.bm.surfaceHigh,
      barrierColor: context.bm.scrim,
      constraints: const BoxConstraints(maxWidth: 480),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => _AllocationEditor(allocation: _allocations[index]),
    );
    if (result != null) {
      setState(() => _allocations[index] = result);
    }
  }

  Future<void> _addCategory() async {
    final used = _allocations.map((a) => a.category.id).toSet();
    final free = mockCategoriesFor(MoneyEntryType.expense)
        .where((c) => !used.contains(c.id))
        .toList();
    if (free.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('Every category is already in this plan')));
      return;
    }
    final picked = await showModalBottomSheet<MockCategory>(
      context: context,
      backgroundColor: context.bm.surfaceHigh,
      barrierColor: context.bm.scrim,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 480),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Add category', style: context.bmText.pageTitle),
            ),
            for (final c in free)
              ListTile(
                leading: Icon(c.icon, color: context.bm.glyph(c.tone)),
                title: Text(c.name,
                    style: TextStyle(color: context.bm.textPrimary)),
                onTap: () => Navigator.of(ctx).pop(c),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _allocations.add(PlanAllocation(category: picked, amount: 0));
    });
    await _edit(_allocations.length - 1);
    // an allocation left at 0 is dropped again
    if (mounted && _allocations.last.amount <= 0) {
      setState(() => _allocations.removeLast());
    }
  }

  @override
  Widget build(BuildContext context) {
    final month = monthYear(ref.watch(clockProvider)());
    // Plans tab (CTO decision A): system back / Esc steps back from Review; on the first step it is a tab root.
    return PopScope(
      canPop: !_review,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _review) _setReview(false);
      },
      child: BmPage(
        bottomNavigationBar: const BmBottomNav(),
        body: Column(
          children: <Widget>[
            BmPageHeader(
              showBack: false,
              title: 'Budget Plan',
              actions: <Widget>[
                BmPill(label: 'Monthly', color: context.bm.accent),
                // v2 (design/v2/Budget): Reports lives on the Budget header.
                BmIconAction(
                  icon: Icons.bar_chart_rounded,
                  tooltip: 'Reports',
                  onPressed: () => context.push('/reports'),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    BmStepIndicator(
                      currentStep: _review ? 2 : 1,
                      labels: const <String>['Details', 'Allocate', 'Review'],
                      tappableSteps: const <int>{1},
                      onStepTap: (_) => _setReview(false),
                    ),
                    const SizedBox(height: 18),
                    _EnvelopeCard(month: month, allocated: _allocated),
                    const SizedBox(height: 12),
                    _UnallocatedCard(unallocated: _unallocated),
                    const SizedBox(height: 18),
                    if (_review)
                      ..._reviewChildren(context)
                    else
                      ..._allocateChildren(context),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _allocateChildren(BuildContext context) {
    return <Widget>[
      Text('Category allocations', style: context.bmText.sectionTitle),
      const SizedBox(height: 10),
      if (_allocations.isEmpty)
        _EmptyAllocations(onAdd: _addCategory)
      else ...<Widget>[
        BmCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              for (var i = 0; i < _allocations.length; i++)
                _AllocationRow(
                  allocation: _allocations[i],
                  last: i == _allocations.length - 1,
                  onTap: () => _edit(i),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _AddCategoryButton(onTap: _addCategory),
        const SizedBox(height: 12),
        const _ThresholdNote(),
      ],
      if (_over) ...<Widget>[
        const SizedBox(height: 12),
        BmErrorBanner(
          message:
              'Allocations exceed the total envelope by ${formatInr(-_unallocated)}. Reduce a category to continue.',
        ),
      ],
      const SizedBox(height: 20),
      // Locked (not tappable) while over-allocated or empty.
      Opacity(
        opacity: _over || _allocations.isEmpty ? 0.5 : 1,
        child: Semantics(
          enabled: !(_over || _allocations.isEmpty),
          child: BmButton(
            label: 'Continue to Review',
            onPressed:
                _over || _allocations.isEmpty ? null : () => _setReview(true),
          ),
        ),
      ),
      const SizedBox(height: 20),
    ];
  }

  List<Widget> _reviewChildren(BuildContext context) {
    return <Widget>[
      Text('Review', style: context.bmText.sectionTitle),
      const SizedBox(height: 10),
      BmCard(
        child: Column(
          children: <Widget>[
            for (var i = 0; i < _allocations.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 16),
              _ReviewRow(
                allocation: _allocations[i],
                spent: _mockSpent[_allocations[i].category.id] ?? 0,
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      Text('The vertical tick on each bar marks the alert threshold.',
          style: context.bmText.caption),
      const SizedBox(height: 20),
      BmComingSoonButton(label: 'Save Plan'),
      const SizedBox(height: 8),
      BmButton(
        label: 'Back to allocation',
        variant: BmButtonVariant.ghost,
        onPressed: () => _setReview(false),
      ),
      const SizedBox(height: 20),
    ];
  }
}

class _EnvelopeCard extends StatelessWidget {
  const _EnvelopeCard({required this.month, required this.allocated});

  final String month;
  final double allocated;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final fraction = mockEnvelope <= 0 ? 0.0 : allocated / mockEnvelope;
    final pct = (fraction * 100).round();
    final over = fraction > 1;
    // v2 (design/v2/Budget): "88% allocated" headline, bar, income + not-yet-allocated line.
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
                  '$month | Monthly Budget',
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              BmIconAction(
                icon: Icons.edit_rounded,
                tooltip: 'Edit envelope',
                color: c.accentText,
                onPressed: comingSoon(context, 'Edit envelope'),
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
          Text('Total envelope: ${formatInr(mockEnvelope)}',
              style: TextStyle(color: c.textSecondary, fontSize: 12)),
        ],
      ),
    );
  }
}

/// Unallocated line: label and colour follow the state (amberText default, successText when zero, dangerText over).
class _UnallocatedCard extends StatelessWidget {
  const _UnallocatedCard({required this.unallocated});

  final double unallocated;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final over = unallocated < 0;
    final done = unallocated == 0;
    final label = over
        ? 'Over-allocated by ${formatInr(-unallocated)}'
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
              formatInr(unallocated),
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

class _AllocationRow extends StatelessWidget {
  const _AllocationRow({
    required this.allocation,
    required this.last,
    required this.onTap,
  });

  final PlanAllocation allocation;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final cat = allocation.category;
    final spent = _mockSpent[cat.id] ?? 0;
    final progress = allocation.amount <= 0 ? 0.0 : spent / allocation.amount;
    return BmTap(
      label:
          'Edit ${cat.name} allocation, ${formatInr(allocation.amount)}, alert at ${allocation.threshold}%',
      onTap: onTap,
      borderRadius: BorderRadius.zero,
      child: SizedBox(
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: last ? null : Border(bottom: BorderSide(color: c.border)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: <Widget>[
                BmInitialAvatar(
                    text: '', icon: cat.icon, tone: cat.tone, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      BmEnvelopeRow(
                        name: cat.name,
                        spentLabel: formatInr(spent),
                        limitLabel: formatInr(allocation.amount),
                        progress: progress,
                        tone: cat.tone,
                      ),
                      Text('Alert at ${allocation.threshold}%',
                          style:
                              TextStyle(color: c.textSecondary, fontSize: 11)),
                      const SizedBox(height: 4),
                    ],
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

class _EmptyAllocations extends StatelessWidget {
  const _EmptyAllocations({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return BmCard(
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
              'Add categories to split your ${formatInr(mockEnvelope)} envelope.',
              textAlign: TextAlign.center,
              style: context.bmText.caption,
            ),
            const SizedBox(height: 12),
            _AddCategoryButton(onTap: onAdd),
          ],
        ),
      ),
    );
  }
}

class _AddCategoryButton extends StatelessWidget {
  const _AddCategoryButton({required this.onTap});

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

class _ThresholdNote extends StatelessWidget {
  const _ThresholdNote();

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

/// Review row: spent / allocation, 8 px bar on `field` (success under the threshold, amber at or past it, danger over
/// 100%), a 2 px tick at the alert threshold, status text and progressbar semantics.
class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.allocation, required this.spent});

  final PlanAllocation allocation;
  final double spent;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final cat = allocation.category;
    final fraction = allocation.amount <= 0 ? 0.0 : spent / allocation.amount;
    final percent = (fraction * 100).round();
    final over = spent > allocation.amount;
    final atThreshold = !over && percent >= allocation.threshold;
    final fill = over ? c.danger : (atThreshold ? c.amber : c.success);
    final statusColor =
        over ? c.dangerText : (atThreshold ? c.amberText : c.successText);
    final status = over
        ? 'Over by ${formatInr(spent - allocation.amount)}'
        : (atThreshold
            ? '$percent% used | alert at ${allocation.threshold}% reached'
            : '$percent% used');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(cat.icon, color: c.glyph(cat.tone), size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(cat.name,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  )),
            ),
            Text.rich(
              TextSpan(
                text: formatInr(spent),
                children: <InlineSpan>[
                  TextSpan(
                    text: ' / ${formatInr(allocation.amount)}',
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
          label: '${cat.name} budget used, $percent percent'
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
                          value: fraction.clamp(0, 1),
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
              fontSize: 12,
              fontWeight: FontWeight.w700,
            )),
      ],
    );
  }
}

/// Allocation editor sheet (UX-THEME-10): amount + alert threshold (75 / 80 / 90) + Save.
class _AllocationEditor extends StatefulWidget {
  const _AllocationEditor({required this.allocation});

  final PlanAllocation allocation;

  @override
  State<_AllocationEditor> createState() => _AllocationEditorState();
}

class _AllocationEditorState extends State<_AllocationEditor> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.allocation.amount <= 0
        ? ''
        : formatInr(widget.allocation.amount).substring(1).replaceAll(',', ''),
  );
  late int _threshold = widget.allocation.threshold;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final error = validateAmount(_amount.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(widget.allocation.copyWith(
      amount: parseMoneyInput(_amount.text)!,
      threshold: _threshold,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final cat = widget.allocation.category;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: '${cat.name} allocation',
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
                      child: Text('${cat.name} allocation',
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
