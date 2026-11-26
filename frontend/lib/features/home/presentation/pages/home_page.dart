import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/v2/bm_rows.dart';
import 'package:flutter/services.dart';
import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/formatting/money.dart';
import 'package:budgetme/core/mock/mock_scenario.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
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
      // v2: the Add button lives in the centre of BmBottomNav.
      // In bottomNavigationBar (not the body) so the FAB floats ABOVE the nav instead of covering its last item.
      bottomNavigationBar: const BmBottomNav(),
      body: _body(context, ref, dashboard),
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<DashboardData> dashboard,
  ) {
    // Above 1.3x text (or on short screens) the header scrolls with the content (UX-THEME-7 v1.1).
    final scrollAll = bmScrollWholePage(context);
    final view = AsyncValueView<DashboardData>(
      value: dashboard,
      onRetry: () => ref.invalidate(dashboardProvider(scenario)),
      data: (d) => _HomeContent(data: d, scrollable: !scrollAll),
    );
    if (scrollAll) {
      return _FocusableScroll(
        child: Column(children: <Widget>[const _HomeHeader(), view]),
      );
    }
    // Fixed header carries the summary card and the stat cards (UX-THEME-7 frame 1).
    return Column(
      children: <Widget>[
        _HomeHeader(data: dashboard.valueOrNull),
        Expanded(child: view),
      ],
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({required this.data, this.scrollable = true});

  final DashboardData data;

  /// False when an ancestor scrolls the whole page (header included).
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Scroll-everything layout: the summary lives in the body; otherwise it is in the fixed header.
          if (!scrollable) ...<Widget>[
            _SummaryBlock(data: data),
            const SizedBox(height: 16),
          ],
          const _QuickActions(),
          const SizedBox(height: 16),
          if (data.insight != null) ...<Widget>[
            _AiInsightBanner(text: data.insight!),
            const SizedBox(height: 16),
          ],
          _SectionHeader(
            title: 'Top Categories',
            seeAllLabel: 'See all budget plans',
            onSeeAll: () => context.go('/budget-plan'),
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
          const SizedBox(height: 84),
        ],
      ),
    );
    return scrollable ? _FocusableScroll(child: content) : content;
  }
}

/// Summary card + the three stat cards (UX-THEME-7): in the fixed header, or in the body when the page scrolls whole.
class _SummaryBlock extends StatelessWidget {
  const _SummaryBlock({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final stack = MediaQuery.of(context).textScaler.scale(1) >= 1.5;
    final stats = <Widget>[
      _QuickStatCard(
        label: 'Income',
        value: formatInr(data.income),
        color: context.bm.successText,
      ),
      _QuickStatCard(
        label: 'Expense',
        value: formatInr(data.spent),
        color: context.bm.dangerText,
      ),
      _QuickStatCard(
        label: 'Savings',
        value: formatInr(data.savings),
        color: context.bm.accentText,
      ),
    ];
    return Column(
      children: <Widget>[
        _BudgetSummaryCard(data: data),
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
  const _HomeHeader({this.data});

  /// When set, the summary card and stat cards sit in the (fixed) header under the greeting row.
  final DashboardData? data;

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
        data == null ? 12 : 16,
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
                          border:
                              Border.all(color: context.bm.surface, width: 1),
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
          if (data != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
              child: _SummaryBlock(data: data!),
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
    final percent = data.percentUsed;
    final over = data.overBudget;
    final stack = MediaQuery.of(context).textScaler.scale(1) >= 1.5;
    final amount = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('${data.monthLabel} Budget',
            style: context.bmText.caption
                .copyWith(color: context.bm.textSecondary)),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            text: formatInr(data.spent),
            children: <InlineSpan>[
              if (data.budget > 0)
                TextSpan(
                  text: ' / ${formatInr(data.budget)}',
                  style: TextStyle(
                    color: context.bm.textSecondary,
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
    );
    final pill = BmPill(
      label: '$percent% used',
      color: over
          ? context.bm.danger
          : (data.spent <= 0 ? context.bm.accent : context.bm.amber),
      icon: over ? Icons.error_outline_rounded : Icons.info_rounded,
    );
    final barColor = over ? context.bm.danger : context.bm.amber;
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
            // at 1.5x text and above the pill wraps below the amount (UX-THEME-7 v1.1)
            if (stack)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[amount, const SizedBox(height: 8), pill],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[Expanded(child: amount), pill],
              ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: data.usedFraction,
                minHeight: 7,
                color: barColor,
                semanticsLabel: over
                    ? 'Budget used, $percent percent, over budget'
                    : 'Budget used, $percent percent',
                semanticsValue: data.usedFraction.toStringAsFixed(2),
                backgroundColor: context.bm.textPrimary.withValues(alpha: 0.12),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  runSpacing: 4,
                  spacing: 12,
                  children: <Widget>[
                    Text('Spent: ${formatInr(data.spent)}',
                        style: context.bmText.caption
                            .copyWith(color: context.bm.textSecondary)),
                    if (over)
                      Text('Over by: ${formatInr(data.overBy)}',
                          style: context.bmText.caption
                              .copyWith(color: context.bm.textSecondary)
                              .copyWith(
                                  color: context.bm.dangerText,
                                  fontWeight: FontWeight.w700))
                    else
                      Text('Left: ${formatInr(data.left)}',
                          style: context.bmText.caption
                              .copyWith(color: context.bm.textSecondary)),
                  ],
                )),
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

class _AiInsightBanner extends StatelessWidget {
  const _AiInsightBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    // v2: the insight card opens the Insights screen.
    return Semantics(
      button: true,
      label: 'AI Insight. ',
      hint: 'Opens insights',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => context.push('/insights'),
        child: _banner(context),
      ),
    );
  }

  Widget _banner(BuildContext context) {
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

class _TopCategoriesCard extends StatelessWidget {
  const _TopCategoriesCard({required this.categories});

  final List<MockCategory> categories;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) {
      return _EmptyCard(
        icon: Icons.receipt_long_rounded,
        title: 'No spending yet',
        message: 'Your top categories appear here once you add expenses.',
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

  final MockCategory category;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final progress =
        category.budget <= 0 ? 0.0 : (category.spent / category.budget);
    final percent = (progress * 100).round();
    return DecoratedBox(
      decoration: BoxDecoration(
        border:
            last ? null : Border(bottom: BorderSide(color: context.bm.border)),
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
                child: Icon(category.icon,
                    color: context.bm.glyph(category.tone), size: 19),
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
                      semanticsLabel:
                          '${category.name} budget used, $percent percent',
                      semanticsValue: progress.clamp(0, 1).toStringAsFixed(2),
                      color: context.bm.glyph(category.tone),
                      backgroundColor:
                          context.bm.textPrimary.withValues(alpha: 0.08),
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
    if (entries.isEmpty) {
      return _EmptyCard(
        icon: Icons.receipt_long_rounded,
        title: 'No transactions yet',
        message: 'Add your first expense to see it here.',
        actionLabel: 'Add expense',
        onAction: () => context.push('/add-expense'),
      );
    }
    return BmCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        children: <Widget>[
          for (var i = 0; i < entries.length; i++)
            _TransactionRow(
                entry: entries[i], now: now, last: i == entries.length - 1),
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow(
      {required this.entry, required this.now, required this.last});

  final MoneyEntry entry;
  final DateTime now;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final color = context.bm.tone(entry.category.tone);
    final income = entry.type == MoneyEntryType.income;
    final day = relativeDayLabel(entry.date, now);
    final when = day == 'Today' ? 'Today ${timeOfDayLabel(entry.date)}' : day;
    return DecoratedBox(
      decoration: BoxDecoration(
        border:
            last ? null : Border(bottom: BorderSide(color: context.bm.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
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
                child: Icon(entry.category.icon,
                    color: context.bm.glyph(entry.category.tone), size: 19),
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
                      style: context.bmText.caption
                          .copyWith(color: context.bm.textSecondary)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatInr(entry.signedAmount, showPlus: income),
              style: TextStyle(
                color: income ? context.bm.successText : context.bm.dangerText,
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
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

/// FE-070: a scrollable region must be keyboard reachable (axe scrollable-region-focusable): Tab focuses it and
/// the arrow / page keys scroll it.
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

/// v2 quick actions (design/v2/Main): Expense, Income, Split, Bills.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, BmTone, VoidCallback)>[
      (
        Icons.remove_rounded,
        'Expense',
        BmTone.danger,
        () => context.push('/add-expense')
      ),
      (
        Icons.add_rounded,
        'Income',
        BmTone.success,
        comingSoon(context, 'Add income')
      ),
      (
        Icons.call_split_rounded,
        'Split',
        BmTone.accent,
        () => context.push('/group-split')
      ),
      (
        Icons.event_repeat_rounded,
        'Bills',
        BmTone.amber,
        () => context.push('/recurring')
      ),
    ];
    return Row(
      children: <Widget>[
        for (final it in items)
          Expanded(
            child: BmTap(
              label: it.$2,
              onTap: it.$4,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: <Widget>[
                    BmInitialAvatar(
                        text: '', icon: it.$1, tone: it.$3, size: 48),
                    const SizedBox(height: 6),
                    Text(it.$2,
                        style: TextStyle(
                            color: context.bm.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
