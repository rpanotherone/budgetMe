import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/budgets/application/plan_draft.dart';
import 'package:spenticals/features/budgets/application/plans_providers.dart';
import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/budgets/data/plans_repository.dart';
import 'package:spenticals/features/budgets/presentation/widgets/plan_actions.dart';
import 'package:spenticals/features/budgets/presentation/widgets/plan_view.dart';
import 'package:spenticals/features/budgets/presentation/widgets/plan_wizard.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// URL names of the wizard steps (`/budget-plan?step=allocate`). The step is page state mirrored into history so a
/// browser Back steps back; there is no route per step (CTO decision A).
const List<String> _stepNames = <String>['details', 'allocate', 'review'];

int? _stepIndex(String? name) {
  final i = _stepNames.indexOf(name ?? '');
  return i < 0 ? null : i;
}

enum _PlanMenu { edit, archive, delete }

/// The Plans tab (`/budget-plan`, CTO decision A: the bottom nav stays visible on every state). By default it shows
/// the plan of the viewed month (current month, with a month switcher) from the Plans API for the current group.
/// "Create plan" / "Edit plan" open the Details -> Allocate -> Review wizard on the same page; Review saves the plan
/// and all allocations with one atomic bulk call. VIEWER is read only.
class BudgetPlanPage extends ConsumerStatefulWidget {
  const BudgetPlanPage({this.step, super.key});

  /// `details`, `allocate` or `review` from the `?step=` query; null shows the plan.
  final String? step;

  @override
  ConsumerState<BudgetPlanPage> createState() => _BudgetPlanPageState();
}

class _BudgetPlanPageState extends ConsumerState<BudgetPlanPage> {
  PlanDraft? _draft;
  int? _step;
  bool _saving = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // A reload on ?step=... has no draft in memory: show the plan again.
    if (_stepIndex(widget.step) != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncUrl(null);
      });
    }
  }

  @override
  void didUpdateWidget(BudgetPlanPage old) {
    super.didUpdateWidget(old);
    if (old.step == widget.step) return;
    final i = _stepIndex(widget.step);
    // Browser history moved: follow it (the draft stays in this State while the page lives).
    _step = (i != null && _draft != null) ? i : null;
  }

  void _syncUrl(int? step) {
    final router = GoRouter.maybeOf(context);
    router?.go(step == null
        ? '/budget-plan'
        : '/budget-plan?step=${_stepNames[step]}');
  }

  void _go(int? step) {
    setState(() => _step = step);
    _syncUrl(step);
  }

  void _exitWizard() {
    setState(() {
      _draft = null;
      _step = null;
      _saving = false;
    });
    _syncUrl(null);
  }

  void _startCreate(PlanMonth month) {
    _draft = PlanDraft.create(month: month);
    _go(stepDetails);
  }

  void _startEdit(PlanSummary s) {
    _draft = PlanDraft.edit(s);
    _go(stepDetails);
  }

  Future<void> _copyFromLastMonth(Group group, PlanMonth month) async {
    setState(() => _busy = true);
    try {
      final plan = await ref
          .read(plansRepositoryProvider)
          .create(group.id, month: month, copyFromPrevious: true);
      refreshPlans(ref);
      if (!mounted) return;
      final copied = plan.copiedAllocations ?? 0;
      final skipped = plan.skippedAllocations ?? 0;
      showGroupSnack(
        context,
        'Copied $copied ${copied == 1 ? 'allocation' : 'allocations'} from last month'
        '${skipped > 0 ? ' ($skipped skipped: their category is hidden or archived)' : ''}.',
      );
    } catch (error) {
      if (!mounted) return;
      await reportPlanFailure(context, ref, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _archive(Group group, PlanSummary s) async {
    final ok = await confirmGroupAction(
      context,
      title: 'Archive this plan?',
      message:
          'The plan becomes read only and ${s.plan.month.label} is free for a new plan. You can restore it later if that month is still free.',
      confirmLabel: 'Archive',
    );
    if (!ok || !mounted) return;
    await runPlanAction(
      context,
      ref,
      () => ref.read(plansRepositoryProvider).archive(group.id, s.plan.id),
      success: 'Plan archived.',
    );
  }

  Future<void> _delete(Group group, PlanSummary s) async {
    final ok = await confirmGroupAction(
      context,
      title: 'Delete this plan?',
      message:
          'This permanently deletes the plan and its allocations. It cannot be undone. A plan that has transactions cannot be deleted; archive it instead.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    await runPlanAction(
      context,
      ref,
      () => ref.read(plansRepositoryProvider).delete(group.id, s.plan.id),
      success: 'Plan deleted.',
    );
  }

  /// Review -> Save plan: create the plan if it does not exist yet, then replace its allocations (and total) with ONE
  /// bulk call. When the bulk call fails after the create, the plan id is kept so a retry only repeats the bulk call.
  Future<void> _save(Group group) async {
    final d = _draft;
    if (d == null || _saving) return;
    setState(() => _saving = true);
    final repo = ref.read(plansRepositoryProvider);
    try {
      var planId = d.planId;
      if (planId == null) {
        final plan = await repo.create(group.id,
            month: d.month, totalPaise: d.totalPaise, name: d.nameForCreate);
        planId = plan.id;
        d.planId = plan.id;
      }
      await repo.replaceAllocations(
        group.id,
        planId,
        <AllocationDraft>[for (final a in d.allocations) a.toRequest()],
        totalPaise: d.totalPaise,
      );
      final newName = d.nameChange;
      if (newName != null) {
        await repo.update(group.id, planId, name: newName);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      final outcome = await reportPlanFailure(context, ref, error);
      if (!mounted) return;
      if (outcome == PlanFailureOutcome.groupGone ||
          outcome == PlanFailureOutcome.planGone ||
          outcome == PlanFailureOutcome.notAllowed) {
        _exitWizard();
      }
      return;
    }
    ref.read(selectedPlanMonthProvider.notifier).select(d.month);
    refreshPlans(ref);
    if (!mounted) return;
    _exitWizard();
    showGroupSnack(context, 'Plan saved.');
  }

  Future<void> _refresh(PlanKey key) async {
    ref.invalidate(currentPlanProvider);
    try {
      await ref.read(currentPlanProvider(key).future);
    } catch (_) {
      // The error state of the page shows the problem.
    }
  }

  Widget _header({List<Widget> extra = const <Widget>[]}) {
    return BmPageHeader(
      showBack: false,
      title: 'Budget Plan',
      actions: <Widget>[
        BmPill(label: 'Monthly', color: context.bm.accent),
        // v2 (design/v2/Budget): Reports lives on the Budget header.
        if (showUnfinishedControls) BmIconAction(
          icon: Icons.bar_chart_rounded,
          tooltip: 'Reports',
          onPressed: () => context.push('/reports'),
        ),
        ...extra,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final group = ref.watch(currentGroupProvider);
    final inWizard = _step != null && _draft != null;
    // Plans tab (CTO decision A): system back / Esc steps back from Allocate and Review; on the first step it is a tab
    // root. While saving, back is ignored.
    return PopScope(
      canPop: !_saving && (!inWizard || _step == stepDetails),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _saving) return;
        final s = _step;
        if (inWizard && s != null && s > stepDetails) _go(s - 1);
      },
      child: BmPage(
        bottomNavigationBar: const BmBottomNav(),
        body: group.when(
          skipError: true,
          loading: () => Column(
            children: <Widget>[
              _header(),
              const Expanded(child: BmLoading(label: 'Loading budget')),
            ],
          ),
          error: (error, _) => Column(
            children: <Widget>[
              _header(),
              Expanded(
                child: BmErrorState(
                  message: apiErrorMessage(error),
                  onRetry: () => ref.invalidate(groupsListProvider),
                ),
              ),
            ],
          ),
          data: (g) => inWizard ? _wizard(g) : _viewer(g),
        ),
      ),
    );
  }

  Widget _wizard(Group group) {
    final d = _draft!;
    return Column(
      children: <Widget>[
        _header(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: PlanWizard(
              draft: d,
              step: _step!,
              group: group,
              saving: _saving,
              onStep: _go,
              onChanged: () => setState(() {}),
              onSave: () => _save(group),
              onCancel: _exitWizard,
            ),
          ),
        ),
      ],
    );
  }

  Widget _viewer(Group group) {
    final month = ref.watch(viewedPlanMonthProvider);
    final key = PlanKey(group.id, month);
    final summary = ref.watch(currentPlanProvider(key));
    final previousExists = ref
            .watch(currentPlanProvider(PlanKey(group.id, month.previous)))
            .valueOrNull !=
        null;
    final s = summary.valueOrNull;
    final menu = (s != null && group.canEditCategories)
        ? PopupMenuButton<_PlanMenu>(
            tooltip: 'Plan actions',
            color: context.bm.cardHigh,
            onSelected: (a) => switch (a) {
              _PlanMenu.edit => _startEdit(s),
              _PlanMenu.archive => _archive(group, s),
              _PlanMenu.delete => _delete(group, s),
            },
            itemBuilder: (_) => <PopupMenuEntry<_PlanMenu>>[
              for (final (a, label) in const <(_PlanMenu, String)>[
                (_PlanMenu.edit, 'Edit plan'),
                (_PlanMenu.archive, 'Archive plan'),
                (_PlanMenu.delete, 'Delete plan'),
              ])
                PopupMenuItem<_PlanMenu>(
                  value: a,
                  height: bmMinTapTarget,
                  child: Text(
                    label,
                    style: TextStyle(
                      color: a == _PlanMenu.delete
                          ? context.bm.dangerText
                          : context.bm.textPrimary,
                    ),
                  ),
                ),
            ],
            child: SizedBox(
              width: bmMinTapTarget,
              height: bmMinTapTarget,
              child: Icon(Icons.more_vert_rounded,
                  color: context.bm.textSecondary),
            ),
          )
        : null;
    return Column(
      children: <Widget>[
        _header(extra: <Widget>[if (menu != null) menu]),
        Expanded(
          child: PlanView(
            group: group,
            month: month,
            summary: summary,
            previousExists: previousExists,
            busy: _busy,
            onMonthChanged: (m) =>
                ref.read(selectedPlanMonthProvider.notifier).select(m),
            onCreate: () => _startCreate(month),
            onCopy: () => _copyFromLastMonth(group, month),
            onEdit: _startEdit,
            onRetry: () {
              final e = summary.error;
              if (e is PlanNotFoundFailure && e.isGroupMissing) {
                ref.read(selectedGroupIdProvider.notifier).select(null);
                ref.invalidate(groupsListProvider);
              }
              ref.invalidate(currentPlanProvider);
            },
            onRefresh: () => _refresh(key),
          ),
        ),
      ],
    );
  }
}
