import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/formatting/money.dart';
import 'package:budgetme/core/mock/mock_scenario.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/layout/bm_page.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:budgetme/core/widgets/states/bm_states.dart';
import 'package:budgetme/features/categories/data/mock_categories.dart';
import 'package:budgetme/features/transactions/data/money_entry.dart';
import 'package:budgetme/features/transactions/data/transactions_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({this.scenario = MockScenario.data, super.key});

  /// Which mock state to show (loading / empty / error / data). Router passes `?mock=` in non-release builds.
  final MockScenario scenario;

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  MoneyEntryType? _filter; // null = All
  String _query = '';
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<MoneyEntry> _apply(List<MoneyEntry> all) {
    final q = _query.trim().toLowerCase();
    return all.where((e) {
      if (_filter != null && e.type != _filter) return false;
      if (q.isEmpty) return true;
      return e.title.toLowerCase().contains(q) ||
          e.category.name.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(transactionsProvider(widget.scenario));
    return BmPage(
      // One merged node: the label and the tap action live on the same node (a nested duplicate would break lookups).
      floatingActionButton: MergeSemantics(
        child: Semantics(
          label: 'Add expense',
          child: DecoratedBox(
            // Soft brand glow like the approved frames, instead of the default Material elevation ring.
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: context.bm.brand.withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: FloatingActionButton(
              onPressed: () => context.push('/add-expense'),
              backgroundColor: context.bm.brand,
              foregroundColor: context.bm.onBrand,
              elevation: 0,
              focusElevation: 0,
              hoverElevation: 0,
              highlightElevation: 0,
              shape: const CircleBorder(),
              child: const Icon(Icons.add_rounded),
            ),
          ),
        ),
      ),
      // In bottomNavigationBar (not the body) so the FAB floats ABOVE the nav instead of covering its last item.
      bottomNavigationBar: const BmBottomNav(),
      body: _frame(
        context,
        children: <Widget>[
          BmPageHeader(
            title: 'Transactions',
            actions: <Widget>[
              BmIconAction(
                icon: Icons.download_rounded,
                tooltip: 'Export transactions',
                onPressed: () => context.push('/export'),
              ),
              BmIconAction(
                icon: Icons.search_rounded,
                tooltip: 'Search transactions',
                onPressed: _searchFocus.requestFocus,
              ),
            ],
          ),
          _FilterBar(
            controller: _search,
            focusNode: _searchFocus,
            filter: _filter,
            onQuery: (v) => setState(() => _query = v),
            onFilter: (f) => setState(() => _filter = f),
          ),
          _listArea(
            context,
            AsyncValueView<TransactionsData>(
              value: async,
              onRetry: () =>
                  ref.invalidate(transactionsProvider(widget.scenario)),
              isEmpty: (d) => d.entries.isEmpty,
              empty: BmEmptyState(
                icon: Icons.receipt_long_rounded,
                title: 'No transactions yet',
                message: 'Add your first expense to see it here.',
                muted: true,
                primaryAction: true,
                actionLabel: 'Add expense',
                onAction: () => context.push('/add-expense'),
              ),
              data: (d) => _TransactionsBody(
                data: d,
                visible: _apply(d.entries),
                filtering: _filter != null || _query.trim().isNotEmpty,
                query: _query.trim(),
                onClear: () => setState(() {
                  _filter = null;
                  _query = '';
                  _search.clear();
                }),
                inScroll: bmScrollWholePage(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Header above a scrolling list normally; the whole page scrolls as one on short screens / large text.
  Widget _frame(BuildContext context, {required List<Widget> children}) {
    if (bmScrollWholePage(context)) {
      return SingleChildScrollView(child: Column(children: children));
    }
    return Column(children: children);
  }

  Widget _listArea(BuildContext context, Widget child) =>
      bmScrollWholePage(context) ? child : Expanded(child: child);
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.controller,
    required this.focusNode,
    required this.filter,
    required this.onQuery,
    required this.onFilter,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final MoneyEntryType? filter;
  final ValueChanged<String> onQuery;
  final ValueChanged<MoneyEntryType?> onFilter;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      decoration: BoxDecoration(
        color: context.bm.surface,
        border: Border(bottom: BorderSide(color: context.bm.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onQuery,
            textInputAction: TextInputAction.search,
            style: context.bmText.body.copyWith(color: context.bm.textPrimary),
            decoration: InputDecoration(
              hintText: 'Search transactions...',
              prefixIcon: Icon(Icons.search_rounded,
                  color: context.bm.textTertiary, size: 18),
              isDense: true,
              suffixIcon: controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        controller.clear();
                        onQuery('');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                _FilterChip(
                  label: 'All',
                  selected: filter == null,
                  color: context.bm.brand,
                  onTap: () => onFilter(null),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: 'Expense',
                  selected: filter == MoneyEntryType.expense,
                  color: context.bm.textSecondary,
                  neutral: true,
                  onTap: () => onFilter(MoneyEntryType.expense),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: 'Income',
                  selected: filter == MoneyEntryType.income,
                  color: context.bm.success,
                  onTap: () => onFilter(MoneyEntryType.income),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: 'More filters',
                  selected: false,
                  color: context.bm.accent,
                  onTap: () => showComingSoon(context, 'More filters'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.neutral = false,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  /// Neutral chip (Expense): field fill + secondary text instead of a tint.
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final fill = neutral ? c.field : color.withValues(alpha: 0.18);
    final text = neutral ? c.textSecondary : c.legible(color);
    return Semantics(
      selected: selected,
      child: BmTap(
        label: '$label filter',
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        // 32 dp visual chip inside the 48 dp hit area
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(999),
            border:
                selected ? Border.all(color: c.accentText, width: 1.5) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (selected) ...<Widget>[
                Icon(Icons.check_rounded, size: 14, color: c.accentText),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  color: text,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransactionsBody extends ConsumerWidget {
  const _TransactionsBody({
    required this.data,
    required this.visible,
    required this.filtering,
    required this.inScroll,
    required this.query,
    required this.onClear,
  });

  final String query;
  final VoidCallback onClear;

  final TransactionsData data;
  final List<MoneyEntry> visible;
  final bool filtering;

  /// True when an ancestor already scrolls: render in flow instead of Expanded + own scroll view.
  final bool inScroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final children = <Widget>[];
    final groups = <String, List<MoneyEntry>>{};
    for (final e in visible) {
      groups
          .putIfAbsent(relativeDayLabel(e.date, now), () => <MoneyEntry>[])
          .add(e);
    }
    for (final g in groups.entries) {
      children.add(_DateLabel(g.key));
      children.add(BmCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Column(
          children: <Widget>[
            for (var i = 0; i < g.value.length; i++)
              _TransactionListRow(
                  entry: g.value[i], last: i == g.value.length - 1),
          ],
        ),
      ));
    }
    Widget noResults() => BmEmptyState(
          icon: Icons.search_rounded,
          muted: true,
          title: query.isEmpty
              ? 'No matching transactions'
              : 'No matches for “$query”',
          message: 'Try a different word or clear the filters.',
          actionLabel: 'Clear filters',
          onAction: onClear,
        );
    return Column(
      children: <Widget>[
        _SummaryStrip(data: data),
        if (inScroll)
          visible.isEmpty
              ? noResults()
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: children,
                  ),
                )
        else
          Expanded(
            child: visible.isEmpty
                ? noResults()
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: children,
                    ),
                  ),
          ),
      ],
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.data});

  final TransactionsData data;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: _summaryRow(context),
    );
  }

  Widget _summaryRow(BuildContext context) {
    final stack = MediaQuery.of(context).textScaler.scale(1) >= 1.5;
    final cells = <Widget>[
      _SummaryCell(
          label: 'Total out',
          value: formatInr(data.totalOut),
          color: context.bm.dangerText),
      _SummaryCell(
          label: 'Total in',
          value: formatInr(data.totalIn),
          color: context.bm.successText),
      _SummaryCell(
          label: 'Entries',
          value: '${data.count}',
          color: context.bm.textPrimary),
    ];
    if (stack) {
      return Column(
        children: <Widget>[
          for (var i = 0; i < cells.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: cells[i]),
          ],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < cells.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: cells[i]),
          ],
        ],
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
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
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: context.bmText.caption),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: TextStyle(color: color, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }
}

class _DateLabel extends StatelessWidget {
  const _DateLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 6),
      child: Semantics(
        header: true,
        child: Text(
          label.toUpperCase(),
          style: TextStyle(
            color: context.bm.textTertiary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

IconData _metaIcon(String meta) => switch (meta) {
      'Receipt' => Icons.photo_camera_outlined,
      'Recurring' => Icons.autorenew_rounded,
      'Verified' => Icons.check_rounded,
      _ => Icons.label_outline_rounded,
    };

class _TransactionListRow extends StatelessWidget {
  const _TransactionListRow({required this.entry, this.last = false});

  final MoneyEntry entry;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final color = context.bm.tone(entry.category.tone);
    final positive = entry.type == MoneyEntryType.income;
    final amount = formatInr(entry.signedAmount, showPlus: positive);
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
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(entry.category.icon,
                      color: context.bm.glyph(entry.category.tone), size: 20)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(entry.title,
                      style: TextStyle(
                          color: context.bm.textPrimary,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      BmPill(label: entry.category.name, color: color),
                      Text(timeOfDayLabel(entry.date),
                          style: context.bmText.caption),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  amount,
                  style: TextStyle(
                    color: positive
                        ? context.bm.successText
                        : context.bm.dangerText,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (entry.meta != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // Decorative 12 px glyph (UX-THEME-8 question 2); the text carries the meaning.
                        ExcludeSemantics(
                          child: Icon(_metaIcon(entry.meta!),
                              size: 12, color: context.bm.textTertiary),
                        ),
                        const SizedBox(width: 4),
                        Text(entry.meta!, style: context.bmText.caption),
                      ],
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
