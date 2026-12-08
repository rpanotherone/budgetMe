import 'package:spenticals/core/ui/coming_soon.dart';
import 'dart:async';

import 'package:spenticals/core/formatting/money.dart';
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
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:spenticals/features/icons/presentation/widgets/category_visuals.dart';
import 'package:spenticals/features/transactions/application/transactions_providers.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/presentation/widgets/transaction_actions.dart';
import 'package:spenticals/features/transactions/presentation/widgets/transaction_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Activity: the transactions of the current group from `GET /groups/{id}/transactions` (docs/transactions/
/// TRANSACTIONS_API.md), paged, with day headers from `dayTotals`, a totals strip from `totals`, filters (type,
/// category, date range, text), pull to refresh, and a detail / edit / delete sheet per row.
class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key});

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _setFilters(TransactionFilters f) =>
      ref.read(activityFiltersProvider.notifier).set(f);

  void _onQuery(String text) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      final f = ref.read(activityFiltersProvider);
      final q = text.trim();
      if (q != f.query) _setFilters(f.copyWith(query: q));
    });
  }

  void _applyQueryNow(String text) {
    _debounce?.cancel();
    final f = ref.read(activityFiltersProvider);
    final q = text.trim();
    if (q != f.query) _setFilters(f.copyWith(query: q));
  }

  void _clearAll() {
    _debounce?.cancel();
    _search.clear();
    ref.read(activityFiltersProvider.notifier).clear();
    setState(() {});
  }

  Future<void> _openFilters(Group group) async {
    final current = ref.read(activityFiltersProvider);
    final result = await showModalBottomSheet<TransactionFilters>(
      context: context,
      backgroundColor: context.bm.surfaceHigh,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => _FiltersSheet(groupId: group.id, initial: current),
    );
    if (result != null) _setFilters(result);
  }

  @override
  Widget build(BuildContext context) {
    final group = ref.watch(currentGroupProvider);
    final filters = ref.watch(activityFiltersProvider);
    final whole = bmScrollWholePage(context);

    final header = BmPageHeader(
      title: 'Activity',
      actions: <Widget>[
        if (showUnfinishedControls) BmIconAction(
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
    );

    return BmPage(
      bottomNavigationBar: const BmBottomNav(),
      body: group.when(
        loading: () => Column(children: <Widget>[
          header,
          const Expanded(child: Center(child: CircularProgressIndicator())),
        ]),
        error: (e, _) => Column(children: <Widget>[
          header,
          Expanded(
            child: BmErrorState(
              message: e.toString(),
              onRetry: () => ref.invalidate(groupsListProvider),
            ),
          ),
        ]),
        data: (g) {
          final query = TransactionsQuery(g.id, filters);
          final async = ref.watch(activityListProvider(query));
          ref.listen<AsyncValue<ActivityList>>(activityListProvider(query),
              (prev, next) {
            final err = next.error;
            // Only a picked group can be "lost"; the personal group failing again must not loop.
            if (err is TransactionNotFoundFailure &&
                err.isGroupMissing &&
                ref.read(selectedGroupIdProvider) != null) {
              ref.read(selectedGroupIdProvider.notifier).select(null);
              ref.invalidate(groupsListProvider);
              showGroupSnack(
                  context, 'That group is no longer available to you.');
            }
          });
          final bar = _FilterBar(
            controller: _search,
            focusNode: _searchFocus,
            filters: filters,
            onQuery: _onQuery,
            onSubmitted: _applyQueryNow,
            onType: (t) => _setFilters(filters.copyWith(type: t)),
            onOpenFilters: () => _openFilters(g),
          );
          final items = _content(context, g, query, async, filters);
          Future<void> refresh() async {
            ref.invalidate(activityListProvider(query));
            try {
              await ref.read(activityListProvider(query).future);
            } catch (_) {
              // The error state shows the failure.
            }
          }

          if (whole) {
            return RefreshIndicator(
              onRefresh: refresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(children: <Widget>[header, bar, ...items]),
              ),
            );
          }
          return Column(
            children: <Widget>[
              header,
              bar,
              Expanded(
                child: RefreshIndicator(
                  onRefresh: refresh,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (n) {
                      if (n.metrics.extentAfter < 240) {
                        unawaited(ref
                            .read(activityListProvider(query).notifier)
                            .loadMore());
                      }
                      return false;
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: items,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Everything under the filter bar as plain widgets (the caller puts them in a ListView or a Column).
  List<Widget> _content(
    BuildContext context,
    Group group,
    TransactionsQuery query,
    AsyncValue<ActivityList> async,
    TransactionFilters filters,
  ) {
    final list = async.valueOrNull;
    if (list == null) {
      if (async.hasError) {
        return <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 340),
            child: BmErrorState(
              message: async.error.toString(),
              onRetry: () => ref.invalidate(activityListProvider(query)),
            ),
          ),
        ];
      }
      return const <Widget>[_ListSkeleton()];
    }
    final now = ref.watch(clockProvider)();
    if (list.items.isEmpty) {
      return <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 340),
          child: filters.isActive
              ? BmEmptyState(
                  icon: Icons.search_rounded,
                  muted: true,
                  title: filters.query.isEmpty
                      ? 'No matching transactions'
                      : 'No matches for “${filters.query}”',
                  message: 'Try a different word or clear the filters.',
                  actionLabel: 'Clear filters',
                  onAction: _clearAll,
                )
              : BmEmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: 'No transactions yet',
                  muted: true,
                  message: group.myRole.canWrite
                      ? 'Add your first expense to see it here.'
                      : 'Nothing has been added to ${group.name} yet.',
                  primaryAction: true,
                  actionLabel: group.myRole.canWrite ? 'Add expense' : null,
                  onAction: group.myRole.canWrite
                      ? () => context.push('/add-expense')
                      : null,
                ),
        ),
      ];
    }

    final out = <Widget>[_SummaryStrip(totals: list.totals)];
    final padded = <Widget>[];
    // Group the (date-sorted) items by day, keeping the server order.
    final groups = <DateTime, List<Transaction>>{};
    for (final t in list.items) {
      groups.putIfAbsent(t.date, () => <Transaction>[]).add(t);
    }
    for (final e in groups.entries) {
      final total = list.dayTotals[e.key];
      final net =
          total?.netPaise ?? e.value.fold<int>(0, (s, t) => s + t.signedPaise);
      padded.add(_DateLabel(
          '${relativeDayLabel(e.key, now)} · ${formatPaise(net, showPlus: net > 0)}'));
      padded.add(BmCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Column(
          children: <Widget>[
            for (var i = 0; i < e.value.length; i++)
              _TransactionRow(
                txn: e.value[i],
                last: i == e.value.length - 1,
                showCreator: group.type != GroupType.personal,
              ),
          ],
        ),
      ));
    }
    padded.add(_ListFooter(
      list: list,
      onMore: () => ref.read(activityListProvider(query).notifier).loadMore(),
    ));
    out.add(Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: padded,
      ),
    ));
    return out;
  }
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading transactions',
      liveRegion: true,
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: <Widget>[
            BmSkeleton(height: 56),
            SizedBox(height: 12),
            BmSkeleton(height: 72),
            SizedBox(height: 12),
            BmSkeleton(height: 72),
            SizedBox(height: 12),
            BmSkeleton(height: 72),
          ],
        ),
      ),
    );
  }
}

class _ListFooter extends StatelessWidget {
  const _ListFooter({required this.list, required this.onMore});

  final ActivityList list;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    if (list.loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (list.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          children: <Widget>[
            Semantics(
              liveRegion: true,
              child: Text("Couldn't load more. ${list.loadMoreError}",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.bm.dangerText)),
            ),
            const SizedBox(height: 8),
            BmButton(
                label: 'Try again',
                variant: BmButtonVariant.secondary,
                fullWidth: false,
                onPressed: onMore),
          ],
        ),
      );
    }
    if (list.hasNext) {
      final left = list.totals.count - list.items.length;
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Center(
          child: BmButton(
            label: left > 0 ? 'Load more ($left left)' : 'Load more',
            variant: BmButtonVariant.secondary,
            fullWidth: false,
            onPressed: onMore,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Center(
        child: Text(
            list.items.length == 1
                ? '1 transaction'
                : '${list.items.length} transactions',
            style: context.bmText.caption
                .copyWith(color: context.bm.textSecondary)),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.controller,
    required this.focusNode,
    required this.filters,
    required this.onQuery,
    required this.onSubmitted,
    required this.onType,
    required this.onOpenFilters,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final TransactionFilters filters;
  final ValueChanged<String> onQuery;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<CategoryType?> onType;
  final VoidCallback onOpenFilters;

  @override
  Widget build(BuildContext context) {
    final extra = filters.extraCount;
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
            onSubmitted: onSubmitted,
            textInputAction: TextInputAction.search,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(100),
              FilteringTextInputFormatter.deny(
                  RegExp(r'[\u0000-\u001F\u007F]')),
            ],
            style: context.bmText.body.copyWith(color: context.bm.textPrimary),
            decoration: InputDecoration(
              hintText: 'Search descriptions...',
              prefixIcon: Icon(Icons.search_rounded,
                  color: context.bm.textSecondary, size: 18),
              isDense: true,
              suffixIcon: controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        controller.clear();
                        onQuery('');
                        onSubmitted('');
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
                  selected: filters.type == null,
                  color: context.bm.brand,
                  onTap: () => onType(null),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: 'Expense',
                  selected: filters.type == CategoryType.expense,
                  color: context.bm.textSecondary,
                  neutral: true,
                  onTap: () => onType(CategoryType.expense),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: 'Income',
                  selected: filters.type == CategoryType.income,
                  color: context.bm.success,
                  onTap: () => onType(CategoryType.income),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: extra == 0 ? 'Filters' : 'Filters · $extra',
                  selected: extra > 0,
                  color: context.bm.accent,
                  onTap: onOpenFilters,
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

/// Category and date range. Returns the new [TransactionFilters] on Apply (also for "Clear").
class _FiltersSheet extends ConsumerStatefulWidget {
  const _FiltersSheet({required this.groupId, required this.initial});

  final String groupId;
  final TransactionFilters initial;

  @override
  ConsumerState<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends ConsumerState<_FiltersSheet> {
  late TransactionFilters _f = widget.initial;

  String? get _rangeError =>
      _f.from != null && _f.to != null && _f.from!.isAfter(_f.to!)
          ? 'The start date must be on or before the end date.'
          : null;

  Future<void> _pickCategory() async {
    final c = await showCategoryPicker(
      context,
      groupId: widget.groupId,
      type: _f.type,
      selectedId: _f.categoryId,
    );
    if (c != null) {
      setState(() => _f = _f.copyWith(categoryId: c.id, categoryName: c.name));
    }
  }

  Future<void> _pickDate({required bool from}) async {
    final now = ref.read(clockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final initial = (from ? _f.from : _f.to) ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked == null) return;
    final d = DateTime(picked.year, picked.month, picked.day);
    setState(() => _f = from ? _f.copyWith(from: d) : _f.copyWith(to: d));
  }

  @override
  Widget build(BuildContext context) {
    final err = _rangeError;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text('Filters', style: context.bmText.pageTitle),
            ),
            const SizedBox(height: 12),
            Text('Category', style: context.bmText.label),
            const SizedBox(height: 6),
            _FieldButton(
              label: 'Category',
              value: _f.categoryName ?? 'All categories',
              icon: Icons.category_rounded,
              onTap: _pickCategory,
              onClear: _f.categoryId == null
                  ? null
                  : () => setState(() =>
                      _f = _f.copyWith(categoryId: null, categoryName: null)),
            ),
            const SizedBox(height: 12),
            Text('Date range', style: context.bmText.label),
            const SizedBox(height: 6),
            _FieldButton(
              label: 'From',
              value: _f.from == null ? 'Any' : dayMonthYear(_f.from!),
              icon: Icons.calendar_month_rounded,
              onTap: () => _pickDate(from: true),
              onClear: _f.from == null
                  ? null
                  : () => setState(() => _f = _f.copyWith(from: null)),
            ),
            const SizedBox(height: 8),
            _FieldButton(
              label: 'To',
              value: _f.to == null ? 'Any' : dayMonthYear(_f.to!),
              icon: Icons.event_rounded,
              onTap: () => _pickDate(from: false),
              onClear: _f.to == null
                  ? null
                  : () => setState(() => _f = _f.copyWith(to: null)),
            ),
            if (err != null) ...<Widget>[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(err,
                    style:
                        TextStyle(color: context.bm.dangerText, fontSize: 12)),
              ),
            ],
            const SizedBox(height: 16),
            BmButton(
              label: 'Apply filters',
              onPressed:
                  err != null ? null : () => Navigator.of(context).pop(_f),
            ),
            const SizedBox(height: 8),
            BmButton(
              label: 'Clear category and dates',
              variant: BmButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(_f.copyWith(
                  categoryId: null, categoryName: null, from: null, to: null)),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldButton extends StatelessWidget {
  const _FieldButton({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return Row(
      children: <Widget>[
        Expanded(
          child: BmTap(
            label: '$label: $value',
            onTap: onTap,
            child: SizedBox(
              width: double.infinity,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: c.field,
                  border: Border.all(color: c.borderStrong),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(icon, color: c.textTertiary, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('$label: $value',
                          style: context.bmText.body
                              .copyWith(color: c.textPrimary)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (onClear != null)
          BmIconAction(
              icon: Icons.close_rounded,
              tooltip: 'Clear $label',
              onPressed: onClear),
      ],
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.totals});

  final TransactionTotals totals;

  @override
  Widget build(BuildContext context) {
    final stack = MediaQuery.of(context).textScaler.scale(1) >= 1.5;
    final cells = <Widget>[
      _SummaryCell(
          label: 'Spent',
          value: formatPaise(totals.expensePaise),
          color: context.bm.dangerText),
      _SummaryCell(
          label: 'Received',
          value: formatPaise(totals.incomePaise),
          color: context.bm.successText),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: stack
          ? Column(
              children: <Widget>[
                for (var i = 0; i < cells.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 8),
                  SizedBox(width: double.infinity, child: cells[i]),
                ],
              ],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (var i = 0; i < cells.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: cells[i]),
                  ],
                ],
              ),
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
          Text(label,
              style: context.bmText.caption
                  .copyWith(color: context.bm.textSecondary)),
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
            color: context.bm.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({
    required this.txn,
    required this.showCreator,
    this.last = false,
  });

  final Transaction txn;
  final bool last;
  final bool showCreator;

  @override
  Widget build(BuildContext context) {
    final color = categoryColorOrNeutral(context, txn.categoryColor);
    final amount = formatPaise(txn.signedPaise, showPlus: txn.isIncome);
    final by = showCreator ? txn.createdByName : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        border:
            last ? null : Border(bottom: BorderSide(color: context.bm.border)),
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
                CategoryGlyph(icon: txn.categoryIcon, color: txn.categoryColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(txn.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.bm.textPrimary,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          BmPill(label: txn.categoryName, color: color),
                          if (by != null)
                            Text('by $by',
                                style: context.bmText.caption
                                    .copyWith(color: context.bm.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  amount,
                  style: TextStyle(
                    color: txn.isIncome
                        ? context.bm.successText
                        : context.bm.dangerText,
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
