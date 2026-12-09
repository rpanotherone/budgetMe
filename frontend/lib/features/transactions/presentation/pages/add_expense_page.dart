import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_dashed_box.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/categories/application/categories_providers.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/icons/presentation/widgets/category_visuals.dart';
import 'package:spenticals/features/rules/application/rules_providers.dart';
import 'package:spenticals/features/rules/data/rules_repository.dart';
import 'package:spenticals/features/transactions/application/transactions_providers.dart';
import 'package:spenticals/features/transactions/data/expense_validation.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';
import 'package:spenticals/features/transactions/presentation/widgets/transaction_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Add income / expense form. Save is `POST /groups/{id}/transactions` in the current group
/// (docs/transactions/TRANSACTIONS_API.md); the server links the plan of the month. Receipt and Recurring are shown
/// as disabled "Coming soon" controls (modules 8 and 10).
class AddExpensePage extends ConsumerStatefulWidget {
  const AddExpensePage({this.initialType = CategoryType.expense, super.key});

  /// The type the form opens with (Home quick actions preset it through `?type=income`).
  final CategoryType initialType;

  @override
  ConsumerState<AddExpensePage> createState() => _AddExpensePageState();
}

class _AddExpensePageState extends ConsumerState<AddExpensePage> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _note = TextEditingController();

  late final DateTime _today;
  late DateTime _date;
  late CategoryType _type = widget.initialType;
  Category? _category;

  /// The category was filled in by a rule, so the next change of the note may change it again.
  bool _suggested = false;
  bool _touched = false;
  bool _submitted = false;
  final FocusNode _amountFocus = FocusNode();
  final GlobalKey _categoryKey = GlobalKey();
  bool _saving = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    final now = ref.read(clockProvider)();
    _today = DateTime(now.year, now.month, now.day);
    _date = _today;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _amount.text.trim().isNotEmpty ||
      _note.text.trim().isNotEmpty ||
      _category != null ||
      _type != widget.initialType ||
      _date != _today;

  String? get _amountError {
    final e = validateAmount(_amount.text);
    if (e == 'Enter an amount' || e == 'Amount must be greater than 0') {
      return 'Enter an amount greater than ${rupeeSymbol}0.';
    }
    return e;
  }

  String? get _noteError => validateNote(_note.text);
  bool get _valid =>
      _amountError == null && _noteError == null && _category != null;

  void _markTouched() {
    if (!_touched) setState(() => _touched = true);
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('You have unsaved changes that will be lost.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  /// Leaves the form. After a save [toActivity] goes to the Activity list (the refreshed one); a plain close pops.
  void _leave({bool toActivity = false}) {
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (toActivity) {
        context.go('/transactions');
      } else if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    });
  }

  Future<void> _requestClose() async {
    if (_dirty && !_leaving && !await _confirmDiscard()) return;
    if (mounted) _leave();
  }

  String _dateLabel(DateTime now) {
    final rel = relativeDayLabel(_date, now);
    return rel == 'Today' || rel == 'Yesterday'
        ? '$rel, ${dayMonthYear(_date)}'
        : rel;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(_today.year + 1, _today.month, _today.day),
    );
    if (picked != null) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day));
      _markTouched();
    }
  }

  Future<void> _pickCategory(Group group) async {
    final picked = await showCategoryPicker(
      context,
      groupId: group.id,
      type: _type,
      selectedId: _category?.id,
    );
    if (picked != null) {
      setState(() {
        _category = picked;
        _suggested = false;
      });
      _markTouched();
    }
  }

  void _setType(CategoryType type) {
    if (type == _type) return;
    setState(() {
      _type = type;
      if (_category?.type != type) _category = null;
    });
    _applyRules();
    _markTouched();
  }

  /// Fills in the category a keyword rule picks for the note, unless the person chose one.
  void _applyRules() {
    final group = ref.read(currentGroupProvider).valueOrNull;
    if (group == null || (_category != null && !_suggested)) return;
    final id = suggestCategoryId(ref.read(rulesProvider).valueOrNull ?? const <SpendingRule>[], _note.text, _type);
    final list = ref.read(categoryListProvider(CategoriesQuery(groupId: group.id, type: _type))).valueOrNull;
    final match = id == null ? null : list?.find(id);
    if (match?.id == _category?.id) return;
    setState(() {
      _category = match;
      _suggested = match != null;
    });
  }

  Future<void> _save(Group group) async {
    if (_saving) return;
    if (!_valid) {
      setState(() {
        _submitted = true;
        _touched = true;
      });
      // Focus moves to the first invalid control (UX-THEME-9).
      if (_amountError != null) {
        _amountFocus.requestFocus();
      } else if (_category == null && _categoryKey.currentContext != null) {
        Scrollable.ensureVisible(_categoryKey.currentContext!);
      }
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    final note = _note.text.trim();
    try {
      await ref.read(transactionsRepositoryProvider).create(
            group.id,
            type: _type,
            amountPaise: parsePaise(_amount.text)!,
            categoryId: _category!.id,
            date: _date,
            description: note.isEmpty ? null : note,
          );
    } catch (error) {
      if (mounted) setState(() => _saving = false);
      if (!mounted) return;
      final outcome = await reportTransactionFailure(context, ref, error);
      if (!mounted) return;
      switch (outcome) {
        case TransactionFailureOutcome.categoryProblem:
          setState(() => _category = null);
        case TransactionFailureOutcome.groupGone:
        case TransactionFailureOutcome.notAllowed:
          // Nothing to save into any more: the build shows the read-only or missing-group state.
          break;
        case TransactionFailureOutcome.other:
          if (error.toString().toLowerCase().startsWith('category')) {
            setState(() => _category = null);
          }
        case TransactionFailureOutcome.transactionGone:
        case TransactionFailureOutcome.stale:
          break;
      }
      return;
    }
    // The Budget tab (plan summary) and the Activity list must show the new spend.
    refreshTransactions(ref);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('${_type.label} saved')));
    if (mounted) _leave(toActivity: true);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final isExpense = _type == CategoryType.expense;
    final group = ref.watch(currentGroupProvider);
    ref.watch(rulesProvider); // Loaded before the note is typed.
    return PopScope(
      canPop: !_dirty || _leaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && mounted) _leave();
      },
      child: BmPage(
        body: Column(
          children: <Widget>[
            BmPageHeader(
              title: isExpense ? 'Add expense' : 'Add income',
              actions: <Widget>[
                BmPill(label: monthYear(now), color: context.bm.accent),
                const SizedBox(width: 8),
              ],
              showBack: true,
              backIcon: Icons.close_rounded,
              backTooltip: 'Close',
              onBack: _requestClose,
            ),
            Expanded(
              child: group.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => BmErrorState(
                  message: e.toString(),
                  onRetry: () => ref.invalidate(groupsListProvider),
                ),
                data: (g) => g.myRole.canWrite
                    ? _form(context, g, now)
                    : SingleChildScrollView(
                        child: BmEmptyState(
                          icon: Icons.lock_outline_rounded,
                          muted: true,
                          title: 'View only',
                          message:
                              'Your role in ${g.name} is Viewer, so you cannot add transactions. Ask an admin or editor.',
                          actionLabel: 'Back to Activity',
                          onAction: () => context.go('/transactions'),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(BuildContext context, Group group, DateTime now) {
    final isExpense = _type == CategoryType.expense;
    final amountError = _submitted || (_touched && _amount.text.isNotEmpty)
        ? _amountError
        : null;
    final categoryError =
        _submitted && _category == null ? 'Choose a category.' : null;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Saving to ${group.name}', style: context.bmText.caption),
          const SizedBox(height: 10),
          _TypeToggle(type: _type, onChanged: _setType),
          const SizedBox(height: 16),
          _AmountCard(
            controller: _amount,
            errorText: amountError,
            focusNode: _amountFocus,
            onChanged: (_) {
              _markTouched();
              setState(() {});
            },
          ),
          const SizedBox(height: 16),
          _categories(group, categoryError),
          const SizedBox(height: 12),
          _NoteField(
            controller: _note,
            errorText: _noteError,
            onChanged: (_) {
              _markTouched();
              _applyRules();
              setState(() {});
            },
          ),
          const SizedBox(height: 12),
          _PickerField(
            label: 'Date',
            icon: Icons.calendar_month_rounded,
            value: _dateLabel(now),
            onTap: _pickDate,
          ),
          const SizedBox(height: 16),
          if (showUnfinishedControls) ...<Widget>[
            const _ComingSoonControl(
              icon: Icons.refresh_rounded,
              label: 'Recurring',
            ),
            const SizedBox(height: 10),
            const _ComingSoonControl(
              icon: Icons.photo_camera_rounded,
              label: 'Add receipt (photo or PDF)',
              dashed: true,
            ),
            const SizedBox(height: 20),
          ],
          BmButton(
            label: _saving
                ? 'Saving...'
                : (isExpense ? 'Save Expense' : 'Save Income'),
            onPressed: _saving ? null : () => _save(group),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _categories(Group group, String? categoryError) {
    final query = CategoriesQuery(groupId: group.id, type: _type);
    final async = ref.watch(categoryListProvider(query));
    return Column(
      key: _categoryKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Category', style: context.bmText.label),
        const SizedBox(height: 6),
        async.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              FieldMessage(e.toString()),
              const SizedBox(height: 8),
              BmButton(
                label: 'Retry',
                variant: BmButtonVariant.secondary,
                fullWidth: false,
                onPressed: () => ref.invalidate(categoryListProvider(query)),
              ),
            ],
          ),
          data: (list) {
            if (list.categories.isEmpty) {
              return const BmEmptyState(
                icon: Icons.category_rounded,
                muted: true,
                title: 'No categories yet',
                message: 'Add a category from the Categories screen first.',
              );
            }
            var selectable = 0;
            for (final c in list.categories) {
              selectable += 1 + c.children.length;
            }
            return _CategoryTiles(
              categories: list.categories,
              selected: _category,
              errorText: categoryError,
              showMore: selectable > list.categories.length ||
                  list.categories.length > _CategoryTiles.shown,
              onSelected: (c) {
                setState(() {
                  _category = c;
                  _suggested = false;
                });
                _markTouched();
              },
              onMore: () => _pickCategory(group),
            );
          },
        ),
      ],
    );
  }
}

class _TypeToggle extends StatelessWidget {
  const _TypeToggle({required this.type, required this.onChanged});

  final CategoryType type;
  final ValueChanged<CategoryType> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.bm.field,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: <Widget>[
          for (final t in CategoryType.values)
            Expanded(
              child: _ToggleItem(
                label: t.label,
                selected: type == t,
                onTap: () => onChanged(t),
              ),
            ),
        ],
      ),
    );
  }
}

class _ToggleItem extends StatelessWidget {
  const _ToggleItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: BmTap(
        label: label,
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? context.bm.brand : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? context.bm.onBrand : context.bm.textTertiary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _AmountCard extends StatelessWidget {
  const _AmountCard({
    required this.controller,
    required this.errorText,
    required this.onChanged,
    required this.focusNode,
  });

  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String> onChanged;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.brand.withValues(alpha: 0.16),
        border: Border.all(
          color: errorText != null ? c.danger : c.brand.withValues(alpha: 0.3),
          width: errorText != null ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: <Widget>[
            Text('Amount in rupees',
                style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Semantics(
              label: 'Amount in rupees',
              child: Center(
                heightFactor: 1,
                child: IntrinsicWidth(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 90),
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      onChanged: onChanged,
                      textAlign: TextAlign.center,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        LengthLimitingTextInputFormatter(16),
                      ],
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 36,
                        fontWeight: FontWeight.w900,
                      ),
                      decoration: InputDecoration(
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        hintText: '0',
                        prefixText: '$rupeeSymbol ',
                        prefixStyle: TextStyle(
                          color: c.textPrimary,
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                        ),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            if (errorText != null) FieldMessage(errorText!),
          ],
        ),
      ),
    );
  }
}

/// Inline error: icon + text in dangerText, announced as a live region (UX-THEME-9: role alert, not colour alone).
class FieldMessage extends StatelessWidget {
  const FieldMessage(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return Semantics(
      liveRegion: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.error_outline_rounded,
                size: 14, color: c.dangerText),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(message,
                style: TextStyle(color: c.dangerText, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.value,
  });

  final String label;
  final IconData icon;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: context.bmText.label),
        const SizedBox(height: 6),
        BmTap(
          label: '$label: $value',
          onTap: onTap,
          child: SizedBox(
            width: double.infinity,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: context.bm.field,
                border: Border.all(color: context.bm.borderStrong),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: <Widget>[
                  Icon(icon, color: context.bm.textTertiary, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(value,
                          style: context.bmText.body
                              .copyWith(color: context.bm.textPrimary))),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      color: context.bm.textTertiary),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NoteField extends StatelessWidget {
  const _NoteField({
    required this.controller,
    required this.errorText,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Description (optional)', style: context.bmText.label),
        const SizedBox(height: 6),
        Semantics(
          label: 'Description',
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            maxLines: 1,
            // The server refuses control characters (newlines, tabs) in a description.
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.deny(
                  RegExp(r'[\u0000-\u001F\u007F]')),
            ],
            textCapitalization: TextCapitalization.sentences,
            style: context.bmText.body.copyWith(color: context.bm.textPrimary),
            decoration: InputDecoration(
              hintText: 'What was it for? (optional)',
              prefixIcon: Icon(Icons.edit_rounded,
                  color: context.bm.textTertiary, size: 18),
              counterText: '${controller.text.length}/$maxNoteLength',
              counterStyle: context.bmText.caption,
              errorText: errorText,
            ),
          ),
        ),
      ],
    );
  }
}

/// A control whose backend module is not built yet: visibly disabled with a "Coming soon" label, not a fake.
class _ComingSoonControl extends StatelessWidget {
  const _ComingSoonControl({
    required this.icon,
    required this.label,
    this.dashed = false,
  });

  final IconData icon;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final content = Row(
      children: <Widget>[
        Icon(icon, size: 20, color: c.textTertiary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(label,
              style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 8),
        BmPill(label: 'Coming soon', color: c.amber),
      ],
    );
    return Semantics(
      container: true,
      enabled: false,
      button: true,
      label: '$label, coming soon',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: dashed
            ? BmDashedBox(
                color: c.border,
                radius: AppRadius.md,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: content,
              )
            : Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  border: Border.all(color: c.border),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: content,
              ),
      ),
    );
  }
}

/// Category tiles as a radio group (UX-THEME-9): grid of cards, selected = ring + check badge + cardHigh,
/// unselected + error = danger border. The first [shown] top-level categories plus "More" (the full list with
/// sub-categories) when there is more to choose from.
class _CategoryTiles extends StatelessWidget {
  const _CategoryTiles({
    required this.categories,
    required this.selected,
    required this.onSelected,
    required this.onMore,
    required this.showMore,
    this.errorText,
  });

  static const int shown = 7;

  final List<Category> categories;
  final Category? selected;
  final ValueChanged<Category> onSelected;
  final VoidCallback onMore;
  final bool showMore;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final visible = categories.take(shown).toList();
    final sel = selected;
    if (sel != null &&
        !visible.any((v) => v.id == sel.id) &&
        visible.length == shown) {
      visible[shown - 1] = sel;
    } else if (sel != null && !visible.any((v) => v.id == sel.id)) {
      visible.add(sel);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          container: true,
          label: 'Category',
          child: LayoutBuilder(
            builder: (context, box) {
              final w = (box.maxWidth - 24) / 4;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final cat in visible)
                    SizedBox(
                      width: w,
                      child: _tile(
                        context,
                        c,
                        label: cat.name,
                        leading: CategoryGlyph(
                            icon: cat.icon, color: cat.color, size: 34),
                        on: cat.id == sel?.id,
                        onTap: () => onSelected(cat),
                      ),
                    ),
                  if (showMore)
                    SizedBox(
                      width: w,
                      child: _tile(
                        context,
                        c,
                        label: 'More',
                        leading: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: c.field,
                            borderRadius: BorderRadius.circular(AppRadius.xs),
                          ),
                          child: Icon(Icons.more_horiz_rounded,
                              color: c.textSecondary, size: 20),
                        ),
                        on: false,
                        radio: false,
                        onTap: onMore,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: FieldMessage(errorText!),
          ),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    BmColors c, {
    required String label,
    required Widget leading,
    required bool on,
    required VoidCallback onTap,
    bool radio = true,
  }) {
    final err = errorText != null && !on;
    final tile = BmTap(
      label: label,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Stack(
        children: <Widget>[
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            decoration: BoxDecoration(
              color: on ? c.cardHigh : c.card,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: on ? c.accentText : (err ? c.danger : c.border),
                width: 1.5,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                    color: c.shadow,
                    blurRadius: 12,
                    offset: const Offset(0, 2)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                leading,
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: on ? c.textPrimary : c.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (on)
            Positioned(
              right: 6,
              top: 6,
              child: Container(
                width: 16,
                height: 16,
                decoration:
                    BoxDecoration(color: c.accentText, shape: BoxShape.circle),
                child: Icon(Icons.check_rounded, size: 12, color: c.background),
              ),
            ),
        ],
      ),
    );
    return radio
        ? Semantics(inMutuallyExclusiveGroup: true, selected: on, child: tile)
        : tile;
  }
}
