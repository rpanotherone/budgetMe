import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/theme/category_colors.dart';
import 'package:spenticals/core/validation/validators.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/feedback/bm_error_banner.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/categories/application/categories_providers.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_failure.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/categories/presentation/widgets/category_actions.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:spenticals/features/icons/presentation/widgets/category_visuals.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Edit one category of the current group (design/v2/IconManager): preview with the real name, Colour then Icon,
/// "Use this icon" saves through PATCH. A custom category is edited; for a system category the change is saved as
/// the group's override (and can be reset to the default). The category comes from the route (`/categories/:id/edit`).
class IconManagerPage extends ConsumerWidget {
  const IconManagerPage({required this.categoryId, super.key});

  final String categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(currentGroupProvider);
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Edit category', showBack: true),
          Expanded(
            child: group.when(
              skipError: true,
              loading: () => const BmLoading(label: 'Loading category'),
              error: (error, _) => BmErrorState(
                message: apiErrorMessage(error),
                onRetry: () => ref.invalidate(groupsListProvider),
              ),
              data: (g) => _Loader(group: g, categoryId: categoryId),
            ),
          ),
        ],
      ),
    );
  }
}

class _Loader extends ConsumerWidget {
  const _Loader({required this.group, required this.categoryId});

  final Group group;
  final String categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = CategoriesQuery(
        groupId: group.id, includeHidden: true, includeArchived: true);
    final list = ref.watch(categoryListProvider(query));
    return list.when(
      skipError: true,
      loading: () => const BmLoading(label: 'Loading category'),
      error: (error, _) => BmErrorState(
        message: error is CategoryNotFoundFailure && error.isGroupMissing
            ? 'That group is no longer available to you.'
            : apiErrorMessage(error),
        onRetry: () => ref.invalidate(categoryListProvider),
      ),
      data: (all) {
        final c = all.find(categoryId);
        if (c == null) {
          return BmEmptyState(
            title: 'Category not found',
            message: 'It may have been deleted. Go back to the list.',
            icon: Icons.category_rounded,
            actionLabel: 'Back to categories',
            onAction: () => context.go('/categories'),
          );
        }
        return _EditForm(
          key: ValueKey<String>(c.id),
          group: group,
          category: c,
          parentName: all.parentNameOf(c),
        );
      },
    );
  }
}

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({
    required this.group,
    required this.category,
    required this.parentName,
    super.key,
  });

  final Group group;
  final Category category;
  final String? parentName;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  late final TextEditingController _name =
      TextEditingController(text: widget.category.name);
  final TextEditingController _search = TextEditingController();
  late String? _color = canonicalHex(widget.category.color);
  late String? _icon = widget.category.icon;
  String? _nameError;
  String? _formError;
  bool _saving = false;

  Category get _c => widget.category;

  bool get _locked => !widget.group.canEditCategories || _c.archived;

  @override
  void dispose() {
    _name.dispose();
    _search.dispose();
    super.dispose();
  }

  void _leave() {
    if (!mounted) return;
    if (GoRouter.of(context).canPop()) {
      context.pop();
    } else {
      context.go('/categories');
    }
  }

  Future<void> _save({bool reset = false}) async {
    final newName = _name.text.trim();
    if (!reset) {
      final error = validateCategoryName(newName);
      if (error != null) {
        setState(() => _nameError = error);
        return;
      }
    }
    final nameChanged = !reset && newName != _c.name;
    final iconChanged = !reset && _icon != null && _icon != _c.icon;
    final colorChanged =
        !reset && _color != null && _color != canonicalHex(_c.color);
    if (!reset && !nameChanged && !iconChanged && !colorChanged) {
      showGroupSnack(context, 'No changes to save.');
      _leave();
      return;
    }
    setState(() {
      _saving = true;
      _formError = null;
    });
    final repo = ref.read(categoriesRepositoryProvider);
    try {
      if (reset) {
        // A blank string clears the override: name, icon and colour go back to the default.
        await repo.update(widget.group.id, _c.id,
            displayName: '', icon: '', color: '');
      } else {
        await repo.update(
          widget.group.id,
          _c.id,
          // Custom: the category itself. System: the group's override; the default name clears it.
          name: !_c.isSystem && nameChanged ? newName : null,
          displayName: _c.isSystem && nameChanged
              ? (newName == _c.defaultName ? '' : newName)
              : null,
          icon: iconChanged ? _icon : null,
          color: colorChanged ? _color : null,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      if (e is CategoryValidationFailure || e is CategoryConflictFailure) {
        final msg = (e as CategoryFailure).message;
        final aboutName = msg.toLowerCase().contains('name');
        setState(() {
          if (aboutName) {
            _nameError = msg;
          } else {
            _formError = msg;
          }
        });
        if (e is CategoryConflictFailure && !aboutName) {
          await reportCategoryFailure(context, ref, e);
        }
        return;
      }
      await reportCategoryFailure(context, ref, e);
      if (e is CategoryNotFoundFailure && mounted) context.go('/categories');
      return;
    }
    refreshCategories(ref);
    if (!mounted) return;
    showGroupSnack(
        context, reset ? 'Back to the default look.' : 'Category updated.');
    _leave();
  }

  @override
  Widget build(BuildContext context) {
    final previewName =
        _name.text.trim().isEmpty ? _c.name : _name.text.trim();
    final note = !widget.group.canEditCategories
        ? 'You have view-only access in this group, so this category cannot be changed.'
        : _c.archived
            ? 'This category is archived. Restore it before editing.'
            : null;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        BmCard(
          child: Row(
            children: <Widget>[
              CategoryGlyph(icon: _icon, color: _color, size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(previewName,
                        style: TextStyle(
                            color: context.bm.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800)),
                    Text(
                      <String>[
                        'Preview',
                        if (_c.isSystem) 'Default category',
                        if (widget.parentName != null)
                          'In ${widget.parentName}',
                      ].join(' | '),
                      style: context.bmText.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (note != null) ...<Widget>[
          const SizedBox(height: 12),
          BmCard(
            child: Row(
              children: <Widget>[
                Icon(Icons.info_outline_rounded,
                    color: context.bm.textSecondary),
                const SizedBox(width: 10),
                Expanded(child: Text(note, style: context.bmText.body)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        BmTextField(
          label: 'Name',
          hint: 'Category name...',
          icon: Icons.edit_rounded,
          controller: _name,
          enabled: !_locked && !_saving,
          errorText: _nameError,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() => _nameError = null),
          onSubmitted: (_) => _save(),
        ),
        if (_c.isSystem && _c.isRenamed)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Default name: ${_c.defaultName}',
                style: context.bmText.caption),
          ),
        const SizedBox(height: 12),
        BmTextField(
          label: 'Search icons',
          hint: 'food, travel, bill...',
          icon: Icons.search_rounded,
          controller: _search,
          onChanged: (_) => setState(() {}),
        ),
        const MasterSectionLabel('Colour'),
        CategoryColorPicker(
          selected: _color,
          onChanged:
              _locked || _saving ? null : (hex) => setState(() => _color = hex),
        ),
        const MasterSectionLabel('Icon'),
        CategoryIconPicker(
          selected: _icon,
          query: _search.text,
          onChanged:
              _locked || _saving ? null : (k) => setState(() => _icon = k),
        ),
        if (_formError != null) ...<Widget>[
          const SizedBox(height: 12),
          BmErrorBanner(message: _formError!),
        ],
        const SizedBox(height: 18),
        BmButton(
          label: 'Use this icon',
          loading: _saving,
          onPressed: _locked || _saving ? null : () => _save(),
        ),
        if (_c.isSystem && _c.overridden && !_locked) ...<Widget>[
          const SizedBox(height: 8),
          BmButton(
            label: 'Reset to default',
            variant: BmButtonVariant.ghost,
            onPressed: _saving ? null : () => _save(reset: true),
          ),
        ],
      ],
    );
  }
}
