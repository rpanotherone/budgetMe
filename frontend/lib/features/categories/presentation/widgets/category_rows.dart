import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/icons/presentation/widgets/category_visuals.dart';
import 'package:flutter/material.dart';

/// What the row menu can ask for.
enum CategoryMenuAction { edit, addSub, hide, unhide, archive, restore, delete }

/// The actions the API allows for [c] (the caller already knows the role allows writing): everything on a custom
/// category, only edit, add sub-category and hide/unhide on a system one (never archive, restore or delete), and
/// only restore and delete on an archived one.
List<CategoryMenuAction> categoryMenuActions(Category c) {
  if (c.archived) {
    return const <CategoryMenuAction>[
      CategoryMenuAction.restore,
      CategoryMenuAction.delete,
    ];
  }
  return <CategoryMenuAction>[
    CategoryMenuAction.edit,
    if (c.isTopLevel) CategoryMenuAction.addSub,
    if (c.hidden) CategoryMenuAction.unhide else CategoryMenuAction.hide,
    if (!c.isSystem) ...const <CategoryMenuAction>[
      CategoryMenuAction.archive,
      CategoryMenuAction.delete,
    ],
  ];
}

String _menuLabel(CategoryMenuAction a) => switch (a) {
      CategoryMenuAction.edit => 'Edit name, icon and colour',
      CategoryMenuAction.addSub => 'Add sub-category',
      CategoryMenuAction.hide => 'Hide',
      CategoryMenuAction.unhide => 'Unhide',
      CategoryMenuAction.archive => 'Archive',
      CategoryMenuAction.restore => 'Restore',
      CategoryMenuAction.delete => 'Delete',
    };

/// One category row (design/v2/Categories): icon tile, name, "Default" tag and a menu. Hidden categories are
/// dimmed and carry a "Hidden" tag with an Unhide action. No amounts: spent and budget figures come from the
/// transactions and budgets modules.
class CategoryRow extends StatelessWidget {
  const CategoryRow({
    required this.category,
    required this.canEdit,
    required this.onAction,
    this.isChild = false,
    this.parentHidden = false,
    this.note,
    this.last = false,
    this.expanded,
    this.onToggleExpanded,
    super.key,
  });

  final Category category;

  /// A top-level category with sub-categories shows a chevron that folds them: [expanded] is its state and
  /// [onToggleExpanded] flips it. Both null = no chevron (leaf rows, archived list).
  final bool? expanded;
  final VoidCallback? onToggleExpanded;

  /// ADMIN or EDITOR: shows the menu and Unhide / Restore. A VIEWER sees the row read only.
  final bool canEdit;
  final ValueChanged<CategoryMenuAction> onAction;
  final bool isChild;

  /// The parent is hidden, so this row is hidden with it (dimmed; its own flag is what Unhide changes).
  final bool parentHidden;

  /// Extra caption, e.g. "In Groceries" for an archived sub-category.
  final String? note;
  final bool last;

  /// From this text scale the tags drop under the name instead of sitting beside it.
  static const double dropScale = 1.3;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    final c = category;
    final dim = c.hidden || parentHidden;
    final drop = MediaQuery.textScalerOf(context).scale(10) / 10 >= dropScale;
    final caption = <String>[
      if (c.isRenamed) 'Renamed from ${c.defaultName}',
      if (note != null) note!,
      if (c.isTopLevel && c.childCount > 0)
        c.childCount == 1 ? '1 sub-category' : '${c.childCount} sub-categories',
    ].join(' | ');
    final tags = <Widget>[
      if (c.isSystem) BmPill(label: 'Default', color: bm.textSecondary),
      if (c.hidden) BmPill(label: 'Hidden', color: bm.amber),
      if (c.archived) BmPill(label: 'Archived', color: bm.textSecondary),
    ];
    final inlineAction = canEdit && c.hidden
        ? _InlineAction(
            label: 'Unhide',
            semantics: 'Unhide ${c.name}',
            onTap: () => onAction(CategoryMenuAction.unhide))
        : canEdit && c.archived
            ? _InlineAction(
                label: 'Restore',
                semantics: 'Restore ${c.name}',
                onTap: () => onAction(CategoryMenuAction.restore))
            : null;
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border:
              last ? null : Border(bottom: BorderSide(color: bm.border)),
        ),
        child: Padding(
          padding: EdgeInsets.only(left: isChild ? 28 : 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Row(
              children: <Widget>[
                const SizedBox(width: 2),
                CategoryGlyph(
                  icon: c.icon,
                  color: c.color,
                  size: isChild ? 32 : 38,
                  dim: dim,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          c.name,
                          style: TextStyle(
                            color: dim ? bm.textSecondary : bm.textPrimary,
                            fontSize: 14,
                            fontWeight:
                                isChild ? FontWeight.w500 : FontWeight.w800,
                          ),
                        ),
                        if (caption.isNotEmpty)
                          Text(caption, style: context.bmText.caption),
                        if ((drop && tags.isNotEmpty) || inlineAction != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                if (drop) ...tags,
                                if (inlineAction != null) inlineAction,
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (!drop)
                  for (final t in tags)
                    Padding(padding: const EdgeInsets.only(left: 6), child: t),
                if (onToggleExpanded != null)
                  IconButton(
                    tooltip: expanded == true
                        ? 'Collapse ${c.name} sub-categories'
                        : 'Expand ${c.name} sub-categories',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: onToggleExpanded,
                    color: bm.textSecondary,
                    icon: Icon(expanded == true
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded),
                  ),
                if (canEdit)
                  _RowMenu(category: c, onAction: onAction)
                else
                  const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineAction extends StatelessWidget {
  const _InlineAction({
    required this.label,
    required this.semantics,
    required this.onTap,
  });

  final String label;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BmTap(
      label: semantics,
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          label,
          style: TextStyle(
            color: context.bm.accentText,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _RowMenu extends StatelessWidget {
  const _RowMenu({required this.category, required this.onAction});

  final Category category;
  final ValueChanged<CategoryMenuAction> onAction;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<CategoryMenuAction>(
      tooltip: 'Actions for ${category.name}',
      onSelected: onAction,
      color: context.bm.cardHigh,
      itemBuilder: (_) => <PopupMenuEntry<CategoryMenuAction>>[
        for (final a in categoryMenuActions(category))
          PopupMenuItem<CategoryMenuAction>(
            value: a,
            height: bmMinTapTarget,
            child: Text(
              _menuLabel(a),
              style: TextStyle(
                color: a == CategoryMenuAction.delete
                    ? context.bm.dangerText
                    : context.bm.textPrimary,
              ),
            ),
          ),
      ],
      child: SizedBox(
        width: bmMinTapTarget,
        height: bmMinTapTarget,
        child: Icon(Icons.more_horiz_rounded, color: context.bm.textSecondary),
      ),
    );
  }
}
