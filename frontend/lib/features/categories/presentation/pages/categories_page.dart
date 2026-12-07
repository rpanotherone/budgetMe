import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/categories/application/categories_providers.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_failure.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/categories/presentation/widgets/category_actions.dart';
import 'package:spenticals/features/categories/presentation/widgets/category_form.dart';
import 'package:spenticals/features/categories/presentation/widgets/category_rows.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Categories of the current group (design/v2/Categories): Expense / Income tabs with counts from the API, system
/// "Default" tags, sub-categories under their parent, hidden ones dimmed with Unhide, archived ones behind a toggle.
/// The current group is the personal group unless the user switches (see `currentGroupProvider`). A VIEWER only
/// reads; ADMIN and EDITOR can add, edit, hide, archive and delete.
class CategoriesPage extends ConsumerWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(currentGroupProvider);
    return BmPage(
      body: group.when(
        skipError: true,
        loading: () => const _Shell(
          child: BmLoading(label: 'Loading categories'),
        ),
        error: (error, _) => _Shell(
          child: BmErrorState(
            message: apiErrorMessage(error),
            onRetry: () => ref.invalidate(groupsListProvider),
          ),
        ),
        data: (g) => _CategoriesBody(key: ValueKey<String>(g.id), group: g),
      ),
    );
  }
}

/// Header only (no group yet).
class _Shell extends StatelessWidget {
  const _Shell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        const BmPageHeader(title: 'Categories', showBack: true),
        Expanded(child: child),
      ],
    );
  }
}

class _CategoriesBody extends ConsumerStatefulWidget {
  const _CategoriesBody({required this.group, super.key});

  final Group group;

  @override
  ConsumerState<_CategoriesBody> createState() => _CategoriesBodyState();
}

class _CategoriesBodyState extends ConsumerState<_CategoriesBody> {
  CategoryType _type = CategoryType.expense;
  bool _adding = false;
  String? _addParentId;
  bool _showArchived = false;

  Group get _group => widget.group;

  CategoriesQuery get _query =>
      CategoriesQuery(groupId: _group.id, includeHidden: true);
  CategoriesQuery get _archivedQuery => CategoriesQuery(
      groupId: _group.id, includeHidden: true, includeArchived: true);

  void _startAdd({String? parentId}) => setState(() {
        _adding = true;
        _addParentId = parentId;
      });

  Future<void> _refresh() async {
    ref.invalidate(categoryListProvider);
    try {
      await ref.read(categoryListProvider(_query).future);
    } catch (_) {
      // The error state of the list shows the problem.
    }
  }

  Future<void> _switchGroup() async {
    final groups = ref.read(groupsListProvider).valueOrNull ?? const <Group>[];
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Choose a group'),
        children: <Widget>[
          for (final g in groups)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(g.id),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child:
                          Text(g.name),
                    ),
                    if (g.id == _group.id)
                      const Icon(Icons.check_rounded, size: 18),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (picked == null || picked == _group.id) return;
    ref.read(selectedGroupIdProvider.notifier).select(picked);
  }

  Future<void> _onAction(Category c, CategoryMenuAction action) async {
    final repo = ref.read(categoriesRepositoryProvider);
    final gid = _group.id;
    switch (action) {
      case CategoryMenuAction.edit:
        context.push('/categories/${c.id}/edit');
      case CategoryMenuAction.addSub:
        setState(() => _type = c.type);
        _startAdd(parentId: c.id);
      case CategoryMenuAction.hide:
        await runCategoryAction(context, ref, () => repo.hide(gid, c.id),
            success: '${c.name} is hidden in this group.');
      case CategoryMenuAction.unhide:
        await runCategoryAction(context, ref, () => repo.unhide(gid, c.id),
            success: '${c.name} is visible again.');
      case CategoryMenuAction.archive:
        await runCategoryAction(context, ref, () => repo.archive(gid, c.id),
            success: '${c.name} is archived.');
      case CategoryMenuAction.restore:
        await runCategoryAction(context, ref, () => repo.restore(gid, c.id),
            success: '${c.name} is restored.');
      case CategoryMenuAction.delete:
        final ok = await confirmGroupAction(
          context,
          title: 'Delete ${c.name}?',
          message:
              'This permanently deletes the category. It cannot be undone. A category that is already used cannot be deleted; archive it instead.',
          confirmLabel: 'Delete',
        );
        if (!ok || !mounted) return;
        await runCategoryAction(context, ref, () => repo.delete(gid, c.id),
            success: '${c.name} is deleted.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(categoryListProvider(_query));
    final canEdit = _group.canEditCategories;
    final data = list.valueOrNull;
    String tab(CategoryType t) =>
        data == null ? t.label : '${t.label} · ${data.countOf(t)}';
    return Column(
      children: <Widget>[
        BmPageHeader(
          title: 'Categories',
          showBack: true,
          actions: <Widget>[
            if (canEdit)
              BmIconAction(
                icon: Icons.add_rounded,
                tooltip: 'Add category',
                onPressed: () => _startAdd(),
              ),
          ],
        ),
        Expanded(
          child: list.when(
            skipError: true,
            loading: () => const BmLoading(label: 'Loading categories'),
            error: (error, _) {
              final gone =
                  error is CategoryNotFoundFailure && error.isGroupMissing;
              return BmErrorState(
                message: gone
                    ? 'That group is no longer available to you.'
                    : apiErrorMessage(error),
                onRetry: () {
                  if (gone) {
                    ref.read(selectedGroupIdProvider.notifier).select(null);
                    ref.invalidate(groupsListProvider);
                  }
                  ref.invalidate(categoryListProvider);
                },
              );
            },
            data: (cats) => RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  _GroupBar(group: _group, onSwitch: _switchGroup),
                  const SizedBox(height: 12),
                  MasterToggle(
                    items: <String>[
                      tab(CategoryType.expense),
                      tab(CategoryType.income),
                    ],
                    selectedIndex: _type.index,
                    onChanged: (i) => setState(() {
                      _type = CategoryType.values[i];
                      _adding = false;
                    }),
                  ),
                  if (_adding && canEdit)
                    CategoryAddForm(
                      key: ValueKey<String?>('$_type$_addParentId'),
                      groupId: _group.id,
                      initialType: _type,
                      initialParentId: _addParentId,
                      parents: <Category>[
                        for (final c in cats.categories)
                          if (!c.archived) c,
                      ],
                      onCancel: () => setState(() => _adding = false),
                      onDone: (c) {
                        setState(() {
                          _adding = false;
                          _type = c.type;
                        });
                        showGroupSnack(context, 'Added ${c.name}.');
                      },
                    )
                  else
                    ..._content(cats, canEdit),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _content(CategoryList cats, bool canEdit) {
    final tops = cats.ofType(_type);
    return <Widget>[
      if (tops.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: BmEmptyState(
            title: 'No ${_type.label.toLowerCase()} categories',
            message: canEdit
                ? 'Create one to track your ${_type.label.toLowerCase()} your way.'
                : 'Nothing has been set up in this group yet.',
            icon: Icons.category_rounded,
            actionLabel: canEdit ? 'Add category' : null,
            onAction: canEdit ? () => _startAdd() : null,
          ),
        )
      else ...<Widget>[
        const SizedBox(height: 14),
        BmCard(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            children: <Widget>[
              for (var i = 0; i < tops.length; i++)
                _TopGroup(
                  category: tops[i],
                  canEdit: canEdit,
                  last: i == tops.length - 1,
                  onAction: _onAction,
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),
      Text(
        'Default categories can be renamed or hidden, not deleted. Colours follow the chart palette.',
        style: TextStyle(color: context.bm.textSecondary, fontSize: 12),
      ),
      const SizedBox(height: 12),
      if (canEdit && tops.isNotEmpty)
        BmButton(
          label: 'Add category',
          icon: Icons.add_rounded,
          variant: BmButtonVariant.secondary,
          onPressed: () => _startAdd(),
        ),
      const SizedBox(height: 8),
      _ArchivedToggle(
        value: _showArchived,
        onChanged: (v) => setState(() => _showArchived = v),
      ),
      if (_showArchived) _archivedSection(canEdit),
    ];
  }

  Widget _archivedSection(bool canEdit) {
    final archived = ref.watch(categoryListProvider(_archivedQuery));
    return archived.when(
      skipError: true,
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: SizedBox(
          height: 120,
          child: BmLoading(rows: 2, label: 'Loading archived categories'),
        ),
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: BmErrorState(
          title: 'Could not load archived categories',
          message: apiErrorMessage(error),
          onRetry: () => ref.invalidate(categoryListProvider),
        ),
      ),
      data: (all) {
        final rows = <(Category, String?)>[];
        for (final top in all.ofType(_type)) {
          if (top.archived) rows.add((top, null));
          for (final kid in top.children) {
            if (kid.archived) {
              rows.add((kid, top.archived ? null : 'In ${top.name}'));
            }
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const MasterSectionLabel('Archived'),
            if (rows.isEmpty)
              Text('No archived ${_type.label.toLowerCase()} categories.',
                  style: context.bmText.caption)
            else
              BmCard(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: <Widget>[
                    for (var i = 0; i < rows.length; i++)
                      CategoryRow(
                        category: rows[i].$1,
                        note: rows[i].$2,
                        canEdit: canEdit,
                        last: i == rows.length - 1,
                        onAction: (a) => _onAction(rows[i].$1, a),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A top-level category and its sub-categories. The sub-categories fold under their parent (folded by default);
/// adding one opens the group so the new row is visible.
class _TopGroup extends ConsumerWidget {
  const _TopGroup({
    required this.category,
    required this.canEdit,
    required this.last,
    required this.onAction,
  });

  final Category category;
  final bool canEdit;
  final bool last;
  final Future<void> Function(Category, CategoryMenuAction) onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kids = category.children;
    final expanded = ref.watch(expandedCategoriesProvider).contains(category.id);
    final showKids = expanded && kids.isNotEmpty;
    return Column(
      children: <Widget>[
        CategoryRow(
          category: category,
          canEdit: canEdit,
          last: last && !showKids,
          expanded: kids.isEmpty ? null : expanded,
          onToggleExpanded: kids.isEmpty
              ? null
              : () => ref.read(expandedCategoriesProvider.notifier).toggle(category.id),
          onAction: (a) {
            if (a == CategoryMenuAction.addSub) {
              ref.read(expandedCategoriesProvider.notifier).open(category.id);
            }
            onAction(category, a);
          },
        ),
        if (showKids)
          for (var i = 0; i < kids.length; i++)
            CategoryRow(
              category: kids[i],
              isChild: true,
              parentHidden: category.hidden,
              canEdit: canEdit,
              last: last && i == kids.length - 1,
              onAction: (a) => onAction(kids[i], a),
            ),
      ],
    );
  }
}

/// Which group is shown, with my role; tappable when there is more than one group to choose from.
class _GroupBar extends ConsumerWidget {
  const _GroupBar({required this.group, required this.onSwitch});

  final Group group;
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final many = (ref.watch(groupsListProvider).valueOrNull?.length ?? 0) > 1;
    final label = group.name;
    final kind = group.isPersonal ? ', personal group' : '';
    final row = Row(
      children: <Widget>[
        Icon(Icons.groups_rounded, size: 18, color: context.bm.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
                color: context.bm.textPrimary, fontWeight: FontWeight.w800),
          ),
        ),
        GroupRolePill(group.myRole),
        if (many) ...<Widget>[
          const SizedBox(width: 6),
          Icon(Icons.unfold_more_rounded, color: context.bm.textTertiary),
        ],
      ],
    );
    final card = SizedBox(
      width: double.infinity,
      child: BmCard(padding: const EdgeInsets.all(10), child: row),
    );
    if (!many) {
      return Semantics(
        container: true,
        label: 'Group: $label$kind, your role ${group.myRole.label}',
        child: ExcludeSemantics(child: card),
      );
    }
    return BmTap(
      label: 'Group: $label$kind, your role ${group.myRole.label}. Switch group',
      borderRadius: BorderRadius.circular(14),
      onTap: onSwitch,
      child: card,
    );
  }
}

class _ArchivedToggle extends StatelessWidget {
  const _ArchivedToggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: bmMinTapTarget),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text('Show archived',
                  style: TextStyle(
                      color: context.bm.textPrimary,
                      fontWeight: FontWeight.w700)),
            ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
