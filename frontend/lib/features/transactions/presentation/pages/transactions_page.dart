import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/formatting/money.dart';
import 'package:budgetme/core/mock/mock_scenario.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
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
                message: 'Income and expenses you add will show up here.',
                actionLabel: 'Add expense',
                onAction: () => context.push('/add-expense'),
              ),
              data: (d) => _TransactionsBody(
                data: d,
                visible: _apply(d.entries),
                filtering: _filter != null || _query.trim().isNotEmpty,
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
  });

  final TransactionsData data;
  final List<MoneyEntry> visible;
  final bool filtering;

  /// True when an ancestor already scrolls: render in flow instead of Expanded + own scroll view.
  final bool inScroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final children = <Widget>[];
    String? lastLabel;
    for (final e in visible) {
      final label = relativeDayLabel(e.date, now);
      if (label != lastLabel) {
        children.add(_DateLabel(label));
        lastLabel = label;
      }
      children.add(_TransactionListRow(entry: e));
    }
    return Column(
      children: <Widget>[
        _SummaryStrip(data: data),
        if (inScroll)
          visible.isEmpty
              ? const BmEmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'No matching transactions',
                  message: 'Try a different search or filter.',
                )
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
                ? const BmEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No matching transactions',
                    message: 'Try a different search or filter.',
                  )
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
    return Row(
      children: <Widget>[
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
            color: context.bm.textPrimary,
            last: true),
      ],
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
    required this.color,
    this.last = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.bm.surface,
          border: Border(
            right:
                last ? BorderSide.none : BorderSide(color: context.bm.border),
            bottom: BorderSide(color: context.bm.border),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            children: <Widget>[
              Text(label, style: context.bmText.caption),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value,
                    style:
                        TextStyle(color: color, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ),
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

class _TransactionListRow extends StatelessWidget {
  const _TransactionListRow({required this.entry});

  final MoneyEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = context.bm.tone(entry.category.tone);
    final positive = entry.type == MoneyEntryType.income;
    final amount = formatInr(entry.signedAmount, showPlus: positive);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.bm.border)),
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
                  Text(entry.meta!, style: context.bmText.caption),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
