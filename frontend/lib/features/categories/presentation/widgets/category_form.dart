import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/validation/validators.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/feedback/bm_error_banner.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_failure.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/categories/presentation/widgets/category_actions.dart';
import 'package:spenticals/core/theme/category_colors.dart';
import 'package:spenticals/features/icons/presentation/widgets/category_visuals.dart';
import 'package:spenticals/features/icons/data/category_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Add a category or a sub-category (design/v2/Categories). Validates like the backend before the call and shows
/// the server's 400 / 409 message (for example "A category named 'X' already exists here") under the name.
class CategoryAddForm extends ConsumerStatefulWidget {
  const CategoryAddForm({
    required this.groupId,
    required this.initialType,
    required this.parents,
    required this.onDone,
    required this.onCancel,
    this.initialParentId,
    super.key,
  });

  final String groupId;
  final CategoryType initialType;

  /// Top-level, not archived categories a new one can sit under (both types; the form filters by type).
  final List<Category> parents;
  final String? initialParentId;

  /// Called after a successful save with the new category.
  final ValueChanged<Category> onDone;
  final VoidCallback onCancel;

  @override
  ConsumerState<CategoryAddForm> createState() => _CategoryAddFormState();
}

class _CategoryAddFormState extends ConsumerState<CategoryAddForm> {
  final TextEditingController _name = TextEditingController();
  late CategoryType _type;
  String? _parentId;
  String? _color = categoryColorOptions.first.hex;
  String? _icon;
  String? _nameError;
  String? _formError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _parentId = widget.initialParentId;
    final parent = _parent;
    _type = parent?.type ?? widget.initialType;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Category? get _parent {
    for (final p in widget.parents) {
      if (p.id == _parentId) return p;
    }
    return null;
  }

  List<Category> get _parentChoices =>
      <Category>[for (final p in widget.parents) if (p.type == _type) p];

  Future<void> _submit() async {
    final error = validateCategoryName(_name.text);
    setState(() {
      _nameError = error;
      _formError = null;
    });
    if (error != null) return;
    setState(() => _saving = true);
    try {
      final created = await ref.read(categoriesRepositoryProvider).create(
            widget.groupId,
            name: _name.text.trim(),
            type: _type,
            parentId: _parentId,
            icon: _icon,
            color: _color,
          );
      refreshCategories(ref);
      if (mounted) widget.onDone(created);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      if (e is CategoryValidationFailure || e is CategoryConflictFailure) {
        // Name problems (400 bad name, 409 duplicate) belong under the name; the rest in a banner.
        final msg = (e as CategoryFailure).message;
        setState(() {
          if (msg.toLowerCase().contains('name') ||
              msg.toLowerCase().contains('category named')) {
            _nameError = msg;
          } else {
            _formError = msg;
          }
        });
        return;
      }
      if (e is CategoryNotFoundFailure && !e.isGroupMissing) {
        // The chosen parent vanished.
        refreshCategories(ref);
        setState(() {
          _parentId = null;
          _formError = '${e.message} Pick another parent or none.';
        });
        return;
      }
      await reportCategoryFailure(context, ref, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final parent = _parent;
    final choices = _parentChoices;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        MasterSectionLabel(parent == null ? 'Add category' : 'Add sub-category'),
        BmCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              BmTextField(
                label: 'Category name',
                hint: 'Category name...',
                icon: Icons.edit_rounded,
                controller: _name,
                enabled: !_saving,
                errorText: _nameError,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              Text('Type', style: context.bmText.caption),
              const SizedBox(height: 4),
              if (parent == null)
                MasterToggle(
                  items: <String>[
                    for (final t in CategoryType.values) t.label,
                  ],
                  selectedIndex: _type.index,
                  onChanged: (i) {
                    if (_saving) return;
                    setState(() {
                      _type = CategoryType.values[i];
                      if (_parent?.type != _type) _parentId = null;
                    });
                  },
                )
              else
                Text('${_type.label} (a sub-category has the type of its parent)',
                    style: TextStyle(
                        color: context.bm.textPrimary, fontSize: 14)),
              const SizedBox(height: 12),
              Text('Parent category', style: context.bmText.caption),
              const SizedBox(height: 6),
              _ParentSelect(
                value: parent?.id,
                choices: choices,
                enabled: !_saving,
                onChanged: (v) => setState(() => _parentId = v),
              ),
              const SizedBox(height: 12),
              Text('Colour', style: context.bmText.caption),
              CategoryColorPicker(
                selected: _color,
                onChanged:
                    _saving ? null : (hex) => setState(() => _color = hex),
              ),
              const SizedBox(height: 8),
              Text('Icon', style: context.bmText.caption),
              const SizedBox(height: 6),
              CategoryIconPicker(
                selected: _icon,
                onChanged: _saving ? null : (k) => setState(() => _icon = k),
              ),
              if (_formError != null) ...<Widget>[
                const SizedBox(height: 12),
                BmErrorBanner(message: _formError!),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Full-width, 48 dp (FE-062).
        BmButton(
          label: 'Save Category',
          loading: _saving,
          onPressed: _saving ? null : _submit,
        ),
        const SizedBox(height: 8),
        BmButton(
          label: 'Cancel',
          variant: BmButtonVariant.ghost,
          onPressed: _saving ? null : widget.onCancel,
        ),
      ],
    );
  }
}

/// Select box (UX-THEME-13): 48 dp, leading glyph, value and chevron. "None" = top level.
class _ParentSelect extends StatelessWidget {
  const _ParentSelect({
    required this.value,
    required this.choices,
    required this.enabled,
    required this.onChanged,
  });

  final String? value;
  final List<Category> choices;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    Widget item(String label, Widget leading) => Row(children: <Widget>[
          leading,
          const SizedBox(width: 10),
          Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
        ]);
    return Semantics(
      label: 'Parent category',
      container: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: bm.field,
          border: Border.all(color: bm.borderStrong),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String?>(
            value: choices.any((c) => c.id == value) ? value : null,
            isExpanded: true,
            icon: Icon(Icons.keyboard_arrow_down_rounded,
                color: bm.textTertiary),
            style: Theme.of(context)
                .textTheme
                .bodyMedium!
                .copyWith(color: bm.textPrimary, fontSize: 14),
            dropdownColor: bm.cardHigh,
            items: <DropdownMenuItem<String?>>[
              DropdownMenuItem<String?>(
                value: null,
                child: item(
                    'None (top level)',
                    Icon(Icons.category_rounded,
                        size: 18, color: bm.textTertiary)),
              ),
              for (final c in choices)
                DropdownMenuItem<String?>(
                  value: c.id,
                  child: item(
                      c.name,
                      Icon(categoryIcon(c.icon),
                          size: 18,
                          color: categoryColorOrNeutral(context, c.color))),
                ),
            ],
            onChanged: enabled ? onChanged : null,
          ),
        ),
      ),
    );
  }
}

