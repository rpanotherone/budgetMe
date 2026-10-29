import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/formatting/money.dart';
import 'package:budgetme/core/mock/mock_scenario.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/layout/bm_page.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:budgetme/core/widgets/states/bm_states.dart';
import 'package:budgetme/features/auth/application/auth_session_controller.dart';
import 'package:budgetme/features/categories/data/mock_categories.dart';
import 'package:budgetme/features/home/data/dashboard_repository.dart';
import 'package:budgetme/features/transactions/data/money_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class HomePage extends ConsumerWidget {
  const HomePage({this.scenario = MockScenario.data, super.key});

  /// Which mock state to show (loading / empty / error / data). Router passes `?mock=` in non-release builds.
  final MockScenario scenario;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider(scenario));
    return BmPage(
      // One merged node: the label and the tap action live on the same node (a nested duplicate would break lookups).
      floatingActionButton: MergeSemantics(
        child: Semantics(
          label: 'Add expense',
          child: FloatingActionButton(
            onPressed: () => context.push('/add-expense'),
            backgroundColor: context.bm.brand,
            foregroundColor: context.bm.onBrand,
            shape: const CircleBorder(),
            child: const Icon(Icons.add_rounded),
          ),
        ),
      ),
      // In bottomNavigationBar (not the body) so the FAB floats ABOVE the nav instead of covering its last item.
      bottomNavigationBar: const BmBottomNav(),
      body: Column(
        children: <Widget>[
          const _HomeHeader(),
          Expanded(
            child: AsyncValueView<DashboardData>(
              value: dashboard,
              onRetry: () => ref.invalidate(dashboardProvider(scenario)),
              isEmpty: (d) => d.isEmpty,
              empty: BmEmptyState(
                icon: Icons.account_balance_wallet_rounded,
                title: 'No activity yet',
                message:
                    'Add your first income or expense to see your budget here.',
                actionLabel: 'Add expense',
                onAction: () => context.push('/add-expense'),
              ),
              data: (d) => _HomeContent(data: d),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _BudgetSummaryCard(data: data),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _QuickStatCard(
                  label: 'Income',
                  value: formatInr(data.income),
                  color: context.bm.success,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickStatCard(
                  label: 'Expense',
                  value: formatInr(data.spent),
                  color: context.bm.danger,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickStatCard(
                  label: 'Savings',
                  value: formatInr(data.savings),
                  color: context.bm.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (data.insight != null) ...<Widget>[
            _AiInsightBanner(text: data.insight!),
            const SizedBox(height: 16),
          ],
          _SectionHeader(
            title: 'Top Categories',
            seeAllLabel: 'See all categories',
            onSeeAll: () => context.push('/categories'),
          ),
          const SizedBox(height: 8),
          _TopCategoriesCard(categories: data.topCategories),
          const SizedBox(height: 16),
          _SectionHeader(
            title: 'Recent Transactions',
            seeAllLabel: 'See all transactions',
            onSeeAll: () => context.go('/transactions'),
          ),
          const SizedBox(height: 8),
          _RecentTransactionsList(entries: data.recent),
          const SizedBox(height: 16),
          const _SectionHeader(title: 'Explore'),
          const SizedBox(height: 8),
          const _ExploreGrid(),
          const SizedBox(height: 84),
        ],
      ),
    );
  }
}

class _HomeHeader extends ConsumerWidget {
  const _HomeHeader();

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
        20,
        MediaQuery.paddingOf(context).top + bmHeaderTopGap,
        12,
        12,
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
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('$greeting,', style: context.bmText.caption),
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
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                CircleAvatar(
                  radius: 18,
                  backgroundColor: context.bm.card,
                  child: Icon(
                    Icons.notifications_rounded,
                    color: context.bm.textSecondary,
                    size: 18,
                  ),
                ),
                Positioned(
                  top: 1,
                  right: 2,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: context.bm.danger,
                      border: Border.all(color: context.bm.surface, width: 1),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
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
    );
  }
}

class _BudgetSummaryCard extends StatelessWidget {
  const _BudgetSummaryCard({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final percent = (data.usedFraction * 100).round();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.bm.brandContainer,
        border: Border.all(color: context.bm.brandContainerBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('${data.monthLabel} Budget',
                          style: context.bmText.caption),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(
                          text: formatInr(data.spent),
                          children: <InlineSpan>[
                            TextSpan(
                              text: ' / ${formatInr(data.budget)}',
                              style: TextStyle(
                                color: context.bm.textTertiary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        style: TextStyle(
                          color: context.bm.textPrimary,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                BmPill(
                  label: '$percent% used',
                  color: context.bm.amber,
                  icon: Icons.speed_rounded,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: data.usedFraction,
                minHeight: 7,
                color: context.bm.amber,
                backgroundColor: context.bm.textPrimary.withValues(alpha: 0.12),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 4,
              children: <Widget>[
                Text('Spent: ${formatInr(data.spent)}',
                    style: context.bmText.caption),
                const SizedBox(width: 12),
                Text('Left: ${formatInr(data.left)}',
                    style: context.bmText.caption),
              ],
            ),
          ],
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
          Text(label, style: context.bmText.caption),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.bm.legible(color),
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

class _AiInsightBanner extends StatelessWidget {
  const _AiInsightBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.bm.amber.withValues(alpha: 0.12),
        border: Border.all(color: context.bm.amber.withValues(alpha: 0.25)),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.auto_awesome_rounded,
              color: context.bm.amberText,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'AI Insight',
                    style: TextStyle(
                      color: context.bm.amberText,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    text,
                    style: TextStyle(
                      color: context.bm.textSecondary,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
                  color: context.bm.accent,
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

class _TopCategoriesCard extends StatelessWidget {
  const _TopCategoriesCard({required this.categories});

  final List<MockCategory> categories;

  @override
  Widget build(BuildContext context) {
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

  final MockCategory category;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final progress =
        category.budget <= 0 ? 0.0 : (category.spent / category.budget);
    final percent = (progress * 100).round();
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(bottom: BorderSide(color: context.bm.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: context.bm.tone(category.tone).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: SizedBox(
                width: 34,
                height: 34,
                child: Icon(category.icon, color: context.bm.tone(category.tone), size: 19),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    category.name,
                    style: TextStyle(
                      color: context.bm.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0, 1),
                      minHeight: 4,
                      color: context.bm.tone(category.tone),
                      backgroundColor: context.bm.textPrimary.withValues(alpha: 0.08),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  formatInr(category.spent),
                  style: TextStyle(
                    color: context.bm.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$percent% of ${formatInr(category.budget)}',
                  style: TextStyle(
                    color: context.bm.legible(context.bm.tone(category.tone)),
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

class _RecentTransactionsList extends ConsumerWidget {
  const _RecentTransactionsList({required this.entries});

  final List<MoneyEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    return Column(
      children: <Widget>[
        for (var i = 0; i < entries.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 8),
          _TransactionRow(entry: entries[i], now: now),
        ],
      ],
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.entry, required this.now});

  final MoneyEntry entry;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final color = context.bm.tone(entry.category.tone);
    final income = entry.type == MoneyEntryType.income;
    final day = relativeDayLabel(entry.date, now);
    final when = day == 'Today' ? 'Today ${timeOfDayLabel(entry.date)}' : day;
    return BmCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(AppRadius.xs),
            ),
            child: SizedBox(
              width: 34,
              height: 34,
              child: Icon(entry.category.icon, color: color, size: 19),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.title,
                  style: TextStyle(
                    color: context.bm.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text('${entry.category.name} | $when',
                    style: context.bmText.caption),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatInr(entry.signedAmount, showPlus: income),
            style: TextStyle(
              color: context.bm.legible(
                  income ? context.bm.success : context.bm.danger),
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExploreGrid extends StatelessWidget {
  const _ExploreGrid();

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String)>[
      (Icons.insights_rounded, 'Reports', '/reports'),
      (Icons.account_balance_rounded, 'Loans', '/loans'),
      (Icons.trending_up_rounded, 'Investments', '/investments'),
      (Icons.category_rounded, 'Categories', '/categories'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final item in items)
          BmTap(
            label: item.$2,
            onTap: () => context.push(item.$3),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: context.bm.card,
                border: Border.all(color: context.bm.border),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(item.$1, color: context.bm.accent, size: 18),
                  const SizedBox(width: 8),
                  Text(item.$2, style: context.bmText.body),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
