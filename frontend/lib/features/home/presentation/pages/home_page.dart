import 'package:spenticals/features/recurring/application/recurring_providers.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/core/widgets/v2/bm_rows.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:spenticals/features/home/application/dashboard_providers.dart';
import 'package:spenticals/features/home/application/home_layout.dart';
import 'package:spenticals/features/home/data/dashboard_failure.dart';
import 'package:spenticals/features/home/data/dashboard_models.dart';
import 'package:spenticals/features/icons/presentation/widgets/category_visuals.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/presentation/widgets/transaction_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Home: the dashboard of the current group for the current month, from `GET /groups/{gid}/dashboard`
/// (docs/home/HOME_API.md). One read feeds the budget card (remaining, spent, percent used, status; a "Create plan"
/// call to action when the month has no plan), the income / expense / net cards, the top categories, the budget
/// alerts (hidden when empty) and the 5 latest transactions (a tap opens the same detail sheet as Activity).
/// Pull to refresh reloads it. A VIEWER sees everything read only. There are no sample numbers on this screen.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(recurringCatchUpProvider); // adds what came due; harmless when nothing did
    final group = ref.watch(currentGroupProvider);
    return BmPage(
      bottomNavigationBar: const BmBottomNav(),
      body: group.when(
        skipError: true,
        loading: () => const Column(children: <Widget>[
          _HomeHeader(),
          Expanded(child: _HomeSkeleton(scrolls: false)),
        ]),
        // No group at all ("You are not in any group yet.") or the groups list failed: the same error state as the
        // other modules, retry reloads the groups.
        error: (error, _) => Column(children: <Widget>[
          const _HomeHeader(),
          Expanded(
            child: BmErrorState(
              message: apiErrorMessage(error),
              onRetry: () => ref.invalidate(groupsListProvider),
            ),
          ),
        ]),
        data: (g) => _HomeBody(group: g),
      ),
    );
  }
}

class _HomeBody extends ConsumerWidget {
  const _HomeBody({required this.group});

  final Group group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(homeMonthProvider);
    final key = DashboardKey(group.id, month);
    final async = ref.watch(dashboardProvider(key));
    ref.listen<AsyncValue<Dashboard>>(dashboardProvider(key), (prev, next) {
      final err = next.error;
      // Only a picked group can be "lost"; the personal group failing again must not loop.
      if (err is DashboardNotFoundFailure &&
          err.isGroupMissing &&
          ref.read(selectedGroupIdProvider) != null) {
        ref.read(selectedGroupIdProvider.notifier).select(null);
        ref.invalidate(groupsListProvider);
        showGroupSnack(context, 'That group is no longer available to you.');
      }
    });
    final data = async.valueOrNull;
    final scrollAll = bmScrollWholePage(context);

    Future<void> refresh() async {
      ref.invalidate(dashboardProvider(key));
      try {
        await ref.read(dashboardProvider(key).future);
      } catch (_) {
        // The error state shows the failure.
      }
    }

    final summary = data == null
        ? null
        : _SummaryBlock(
            data: data,
            month: month,
            canWrite: group.myRole.canWrite,
          );

    final Widget body;
    if (data != null) {
      body = _HomeContent(
        data: data,
        group: group,
        summary: scrollAll ? summary : null,
      );
    } else if (async.hasError) {
      body = ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 320),
        child: BmErrorState(
          message: async.error.toString(),
          onRetry: () => ref.invalidate(dashboardProvider(key)),
        ),
      );
    } else {
      body = const _HomeSkeleton(scrolls: true);
    }

    // Above 1.3x text (or on short screens) the header scrolls with the content (UX-THEME-7 v1.1).
    if (scrollAll) {
      return RefreshIndicator(
        onRefresh: refresh,
        child: _FocusableScroll(
          child: Column(children: <Widget>[const _HomeHeader(), body]),
        ),
      );
    }
    // Fixed header carries the summary card and the stat cards (UX-THEME-7 frame 1).
    return Column(
      children: <Widget>[
        _HomeHeader(summary: summary),
        Expanded(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: _FocusableScroll(child: body),
          ),
        ),
      ],
    );
  }
}

class _HomeContent extends ConsumerWidget {
  const _HomeContent({
    required this.data,
    required this.group,
    this.summary,
  });

  final Dashboard data;
  final Group group;

  /// Set when the page scrolls whole (the summary lives in the body); otherwise it is in the fixed header.
  final Widget? summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(homeLayoutProvider).valueOrNull ?? const HomeLayout();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (summary != null) ...<Widget>[
            summary!,
            const SizedBox(height: 16),
          ],
          for (final section in layout.visible)
            ...switch (section) {
              HomeSection.quickActions => <Widget>[
                  _QuickActions(group: group),
                  const SizedBox(height: 16),
                ],
              HomeSection.alerts => <Widget>[
                  if (data.alerts.isNotEmpty) ...<Widget>[
                    const _SectionHeader(title: 'Budget alerts'),
                    _AlertsCard(alerts: data.alerts),
                    const SizedBox(height: 16),
                  ],
                ],
              HomeSection.topCategories => <Widget>[
                  _SectionHeader(
                    title: 'Top Categories',
                    seeAllLabel: 'See all budget plans',
                    onSeeAll: () => context.go('/budget-plan'),
                  ),
                  _TopCategoriesCard(categories: data.topCategories, month: data.month),
                  const SizedBox(height: 16),
                ],
              HomeSection.recent => <Widget>[
                  _SectionHeader(
                    title: 'Recent Transactions',
                    seeAllLabel: 'See all transactions',
                    onSeeAll: () => context.go('/transactions'),
                  ),
                  _RecentTransactionsList(transactions: data.recent, group: group),
                ],
            },
          const SizedBox(height: 84),
        ],
      ),
    );
  }
}

/// Budget card + the three stat cards (UX-THEME-7): in the fixed header, or in the body when the page scrolls whole.
class _SummaryBlock extends StatelessWidget {
  const _SummaryBlock({
    required this.data,
    required this.month,
    required this.canWrite,
  });

  final Dashboard data;
  final PlanMonth month;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    final stack = MediaQuery.of(context).textScaler.scale(1) >= 1.5;
    final net = data.totals.netPaise;
    final stats = <Widget>[
      _QuickStatCard(
        label: 'Income',
        value: formatPaise(data.totals.incomePaise),
        color: context.bm.successText,
      ),
      _QuickStatCard(
        label: 'Expense',
        value: formatPaise(data.totals.expensePaise),
        color: context.bm.dangerText,
      ),
      _QuickStatCard(
        label: 'Net',
        value: formatPaise(net),
        color: net < 0 ? context.bm.dangerText : context.bm.accentText,
      ),
    ];
    return Column(
      children: <Widget>[
        data.budget == null
            ? _NoPlanCard(month: month, canWrite: canWrite)
            : _BudgetSummaryCard(budget: data.budget!, month: month),
        const SizedBox(height: 12),
        // Stat cards stack at 1.5x text and above (UX-THEME-7 v1.1).
        if (stack)
          Column(
            children: <Widget>[
              for (var i = 0; i < stats.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: 8),
                SizedBox(width: double.infinity, child: stats[i]),
              ],
            ],
          )
        else
          Row(
            children: <Widget>[
              for (var i = 0; i < stats.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: stats[i]),
              ],
            ],
          ),
      ],
    );
  }
}

class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({this.summary});

  /// When set, the budget card and stat cards sit in the (fixed) header under the greeting row.
  final Widget? summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authSessionControllerProvider).valueOrNull;
    final fullName = profile?.fullName?.trim();
    final displayName =
        (fullName == null || fullName.isEmpty) ? 'Welcome' : fullName;
    final greeting = greetingFor(ref.watch(clockProvider)());
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + bmHeaderTopGap,
        16,
        summary == null ? 12 : 16,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            context.bm.backgroundGradientStart,
            context.bm.surface,
          ],
        ),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('$greeting,',
                        style: context.bmText.caption
                            .copyWith(color: context.bm.textSecondary)),
                    const SizedBox(height: 2),
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.bm.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              BmTap(
                label: 'Notifications',
                onTap: () => context.push('/notifications'),
                borderRadius: BorderRadius.circular(24),
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: context.bm.card,
                  child: Icon(
                    Icons.notifications_rounded,
                    color: context.bm.textSecondary,
                    size: 18,
                  ),
                ),
              ),
              BmTap(
                label: 'Open profile',
                onTap: () => context.go('/profile'),
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  width: 38,
                  height: 38,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: <Color>[context.bm.brand, context.bm.amber],
                    ),
                  ),
                  child: CircleAvatar(
                    backgroundColor: context.bm.surface,
                    child: Text(
                      profile?.initials ?? '?',
                      style: TextStyle(
                        color: context.bm.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (summary != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
              child: summary!,
            ),
        ],
      ),
    );
  }
}

String _statusLabel(BudgetStatus s) => switch (s) {
      BudgetStatus.ok => 'On track',
      BudgetStatus.nearing => 'Nearing limit',
      BudgetStatus.over => 'Over budget',
    };

class _BudgetSummaryCard extends StatelessWidget {
  const _BudgetSummaryCard({required this.budget, required this.month});

  final DashboardBudget budget;
  final PlanMonth month;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final over = budget.isOver;
    final percent = budget.percentLabel;
    final statusColor = switch (budget.status) {
      BudgetStatus.over => c.danger,
      BudgetStatus.nearing => c.amber,
      BudgetStatus.ok => c.success,
    };
    final shown = over ? -budget.remainingPaise : budget.remainingPaise;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.brandContainer,
        border: Border.all(color: c.brandContainerBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('${month.label} Budget',
                style: context.bmText.caption.copyWith(color: c.textSecondary)),
            const SizedBox(height: 4),
            // v2 hero (design/v2/Main): what is LEFT is the headline; spent and budget sit underneath.
            Text(
              formatPaise(shown),
              style: TextStyle(
                color: over ? c.dangerText : c.textPrimary,
                fontSize: 32,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
              ),
            ),
            Text(
              '${over ? 'over' : 'left of'} ${formatPaise(budget.totalPaise)}'
              ' · ${formatPaise(budget.spentPaise)} spent',
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                BmPill(
                  label: '$percent% used',
                  color: statusColor,
                  icon: over ? Icons.error_outline_rounded : Icons.info_rounded,
                ),
                BmPill(label: _statusLabel(budget.status), color: statusColor),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: budget.fraction,
                minHeight: 7,
                color: statusColor,
                semanticsLabel: over
                    ? 'Budget used, $percent percent, over budget'
                    : 'Budget used, $percent percent',
                semanticsValue: budget.fraction.toStringAsFixed(2),
                backgroundColor: c.textPrimary.withValues(alpha: 0.12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The month has no active plan: say so and (for ADMIN / EDITOR) offer "Create plan", which opens the Budget tab.
class _NoPlanCard extends StatelessWidget {
  const _NoPlanCard({required this.month, required this.canWrite});

  final PlanMonth month;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.brandContainer,
        border: Border.all(color: c.brandContainerBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('${month.label} Budget',
                  style:
                      context.bmText.caption.copyWith(color: c.textSecondary)),
              const SizedBox(height: 4),
              Semantics(
                header: true,
                child: Text(
                  'No budget plan yet',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                canWrite
                    ? 'Create a plan to see what is left to spend this month.'
                    : 'There is no budget plan for ${month.label} yet.',
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (canWrite) ...<Widget>[
                const SizedBox(height: 12),
                BmButton(
                  label: 'Create plan',
                  fullWidth: false,
                  icon: Icons.add_rounded,
                  onPressed: () => context.go('/budget-plan'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickStatCard extends StatelessWidget {
  const _QuickStatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return BmCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        children: <Widget>[
          Text(label,
              style: context.bmText.caption
                  .copyWith(color: context.bm.textSecondary)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.seeAllLabel,
    this.onSeeAll,
  });

  final String title;
  final String? seeAllLabel;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                color: context.bm.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        if (onSeeAll != null)
          Semantics(
            label: seeAllLabel ?? 'See all',
            button: true,
            excludeSemantics: true,
            onTap: onSeeAll,
            child: TextButton(
              onPressed: onSeeAll,
              child: Text(
                'See all',
                style: TextStyle(
                  color: context.bm.accentText,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          )
        else
          const SizedBox(height: 48),
      ],
    );
  }
}

Color _statusTextColor(BuildContext context, BudgetStatus? s) => switch (s) {
      BudgetStatus.over => context.bm.dangerText,
      BudgetStatus.nearing => context.bm.amberText,
      _ => context.bm.textSecondary,
    };

class _TopCategoriesCard extends StatelessWidget {
  const _TopCategoriesCard({required this.categories, required this.month});

  final List<DashboardCategory> categories;
  final PlanMonth month;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) {
      return _EmptyCard(
        icon: Icons.receipt_long_rounded,
        title: 'No spending yet',
        message:
            'Your top categories for ${month.label} appear here once you add expenses.',
      );
    }
    return BmCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        children: <Widget>[
          for (var i = 0; i < categories.length; i++)
            _CategoryRow(
              category: categories[i],
              last: i == categories.length - 1,
            ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.last});

  final DashboardCategory category;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final budgeted = category.isBudgeted;
    final percent = category.percentLabel;
    final barColor = switch (category.status) {
      BudgetStatus.over => c.danger,
      BudgetStatus.nearing => c.amber,
      _ => categoryColorOrNeutral(context, category.categoryColor),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: <Widget>[
            CategoryGlyph(
              icon: category.categoryIcon,
              color: category.categoryColor,
              size: 34,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    category.categoryName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  // Unbudgeted category (status null): no bar, nothing to measure against.
                  if (budgeted) ...<Widget>[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: category.fraction,
                        minHeight: 4,
                        semanticsLabel:
                            '${category.categoryName} budget used, $percent percent',
                        semanticsValue: category.fraction.toStringAsFixed(2),
                        color: barColor,
                        backgroundColor: c.textPrimary.withValues(alpha: 0.08),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  formatPaise(category.spentPaise),
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  budgeted
                      ? '$percent% of ${formatPaise(category.allocatedPaise!)}'
                      : 'No budget set',
                  style: TextStyle(
                    color: _statusTextColor(context, category.status),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AlertsCard extends StatelessWidget {
  const _AlertsCard({required this.alerts});

  final List<DashboardCategory> alerts;

  @override
  Widget build(BuildContext context) {
    return BmCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Column(
        children: <Widget>[
          for (var i = 0; i < alerts.length; i++)
            _AlertRow(alert: alerts[i], last: i == alerts.length - 1),
        ],
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.alert, required this.last});

  final DashboardCategory alert;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final over = alert.status == BudgetStatus.over;
    final allocated = alert.allocatedPaise ?? 0;
    final headline = over
        ? 'Over budget by ${formatPaise(alert.overByPaise)}'
        : '${alert.percentLabel}% used (alert at ${alert.alertThresholdPct ?? defaultAlertThreshold}%)';
    final amounts =
        '${formatPaise(alert.spentPaise)} of ${formatPaise(allocated)}';
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.border)),
      ),
      child: BmTap(
        label:
            '${alert.categoryName}, $headline, $amounts. Opens the budget plan',
        onTap: () => context.go('/budget-plan'),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: <Widget>[
                CategoryGlyph(
                  icon: alert.categoryIcon,
                  color: alert.categoryColor,
                  size: 34,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        alert.categoryName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        headline,
                        style: TextStyle(
                          color: _statusTextColor(context, alert.status),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      amounts,
                      style: context.bmText.caption
                          .copyWith(color: c.textSecondary),
                    ),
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

class _RecentTransactionsList extends ConsumerWidget {
  const _RecentTransactionsList({
    required this.transactions,
    required this.group,
  });

  final List<Transaction> transactions;
  final Group group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    if (transactions.isEmpty) {
      final canWrite = group.myRole.canWrite;
      return _EmptyCard(
        icon: Icons.receipt_long_rounded,
        title: 'No transactions yet',
        message: canWrite
            ? 'Add your first expense to see it here.'
            : 'Nothing has been added to ${group.name} yet.',
        actionLabel: canWrite ? 'Add expense' : null,
        onAction: canWrite ? () => context.push('/add-expense') : null,
      );
    }
    return BmCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        children: <Widget>[
          for (var i = 0; i < transactions.length; i++)
            _TransactionRow(
              txn: transactions[i],
              now: now,
              showCreator: group.type != GroupType.personal,
              last: i == transactions.length - 1,
            ),
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({
    required this.txn,
    required this.now,
    required this.showCreator,
    required this.last,
  });

  final Transaction txn;
  final DateTime now;
  final bool showCreator;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final amount = formatPaise(txn.signedPaise, showPlus: txn.isIncome);
    final by = showCreator ? txn.createdByName : null;
    final subtitle =
        '${txn.categoryName} | ${relativeDayLabel(txn.date, now)}${by == null ? '' : ' | by $by'}';
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.border)),
      ),
      child: BmTap(
        label:
            '${txn.title}, ${txn.categoryName}, $amount, ${dayMonthYear(txn.date)}. Open details',
        onTap: () => showTransactionSheet(context, txn),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: <Widget>[
                CategoryGlyph(
                  icon: txn.categoryIcon,
                  color: txn.categoryColor,
                  size: 34,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        txn.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(subtitle,
                          style: context.bmText.caption
                              .copyWith(color: c.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  amount,
                  style: TextStyle(
                    color: txn.isIncome ? c.successText : c.dangerText,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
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

/// An empty card (icon, title, message, optional action) for Home sections with no data yet (UX-THEME-7).
class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: <Widget>[
            Icon(icon, color: context.bm.accentText, size: 32),
            const SizedBox(height: 8),
            Text(title,
                textAlign: TextAlign.center,
                style: context.bmText.sectionTitle),
            const SizedBox(height: 4),
            Text(message,
                textAlign: TextAlign.center,
                style: context.bmText.caption
                    .copyWith(color: context.bm.textSecondary)),
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: 12),
              BmButton(
                label: actionLabel!,
                variant: BmButtonVariant.secondary,
                fullWidth: false,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Loading placeholder shaped like the dashboard (budget card, three stat cards, list rows).
class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton({required this.scrolls});

  /// False inside a bounded area (it then clips instead of overflowing).
  final bool scrolls;

  @override
  Widget build(BuildContext context) {
    const content = Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        children: <Widget>[
          BmSkeleton(height: 150, radius: 16),
          SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(child: BmSkeleton(height: 58)),
              SizedBox(width: 8),
              Expanded(child: BmSkeleton(height: 58)),
              SizedBox(width: 8),
              Expanded(child: BmSkeleton(height: 58)),
            ],
          ),
          SizedBox(height: 16),
          BmSkeleton(height: 72),
          SizedBox(height: 12),
          BmSkeleton(height: 72),
          SizedBox(height: 12),
          BmSkeleton(height: 72),
        ],
      ),
    );
    return Semantics(
      label: 'Loading dashboard',
      container: true,
      liveRegion: true,
      child: ExcludeSemantics(
        child: scrolls
            ? content
            : const SingleChildScrollView(
                physics: NeverScrollableScrollPhysics(),
                child: content,
              ),
      ),
    );
  }
}

/// FE-070: a scrollable region must be keyboard reachable (axe scrollable-region-focusable): Tab focuses it and
/// the arrow / page keys scroll it. Always scrollable so pull to refresh works on short content.
class _FocusableScroll extends StatefulWidget {
  const _FocusableScroll({required this.child});

  final Widget child;

  @override
  State<_FocusableScroll> createState() => _FocusableScrollState();
}

class _FocusableScrollState extends State<_FocusableScroll> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !_controller.hasClients) {
      return KeyEventResult.ignored;
    }
    final pos = _controller.position;
    final double? delta = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => 48,
      LogicalKeyboardKey.arrowUp => -48,
      LogicalKeyboardKey.pageDown => pos.viewportDimension * 0.9,
      LogicalKeyboardKey.pageUp => -pos.viewportDimension * 0.9,
      _ => null,
    };
    if (delta == null) return KeyEventResult.ignored;
    _controller.jumpTo((pos.pixels + delta).clamp(0.0, pos.maxScrollExtent));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: _onKey,
      child: SingleChildScrollView(
        controller: _controller,
        physics: const AlwaysScrollableScrollPhysics(),
        // The engine renders the scroll view as its own DOM element (overflow:scroll) that nothing can merge into;
        // axe accepts it when a focusable node lives inside it, so the focusable "Home content" node is the content
        // wrapper (a descendant of the scroller), not an ancestor (FE-070).
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          focusable: true,
          label: 'Home content',
          child: widget.child,
        ),
      ),
    );
  }
}

/// v2 quick actions (design/v2/Main): Expense and Income open Add expense with the type preset (ADMIN and EDITOR; a
/// VIEWER sees them disabled). Split and Bills are not built yet: shown disabled with "Coming soon", no navigation.
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.group});

  final Group group;

  @override
  Widget build(BuildContext context) {
    final canWrite = group.myRole.canWrite;
    final items = <_QuickAction>[
      _QuickAction(
        icon: Icons.remove_rounded,
        label: 'Expense',
        tone: BmTone.danger,
        onTap:
            canWrite ? () => context.push('/add-expense?type=expense') : null,
        note: canWrite ? null : 'View only',
      ),
      _QuickAction(
        icon: Icons.add_rounded,
        label: 'Income',
        tone: BmTone.success,
        onTap: canWrite ? () => context.push('/add-expense?type=income') : null,
        note: canWrite ? null : 'View only',
      ),
      // Splits need other people, so only a shared group has the shortcut.
      if (!group.isPersonal)
        _QuickAction(
          icon: Icons.call_split_rounded,
          label: 'Split',
          tone: BmTone.accent,
          onTap: () => context.push('/groups/${group.id}/splits'),
        ),
      _QuickAction(
        icon: Icons.event_repeat_rounded,
        label: 'Bills',
        tone: BmTone.amber,
        onTap: () => context.push('/recurring'),
      ),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final it in items) Expanded(child: it),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.tone,
    this.onTap,
    this.note,
  });

  final IconData icon;
  final String label;
  final BmTone tone;

  /// Null = disabled (no tap, no navigation).
  final VoidCallback? onTap;

  /// Caption under a disabled action ("Coming soon", "View only").
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final enabled = onTap != null;
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: <Widget>[
          if (enabled)
            BmInitialAvatar(text: '', icon: icon, tone: tone, size: 48)
          else
            ExcludeSemantics(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: c.field,
                  borderRadius: BorderRadius.circular(48 * 0.32),
                ),
                child: Icon(icon, color: c.textTertiary, size: 24),
              ),
            ),
          const SizedBox(height: 6),
          Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
          if (note != null)
            Text(note!,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w500)),
        ],
      ),
    );
    if (enabled) {
      return BmTap(label: label, onTap: onTap, child: body);
    }
    return Semantics(
      container: true,
      enabled: false,
      button: true,
      label: '$label, ${note!.toLowerCase()}',
      excludeSemantics: true,
      child: body,
    );
  }
}
