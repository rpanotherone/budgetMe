import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/formatting/money.dart';
import 'package:budgetme/core/network/api_error_message.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/layout/bm_page.dart';
import 'package:budgetme/features/categories/data/mock_categories.dart';
import 'package:budgetme/features/transactions/data/expense_draft_sink.dart';
import 'package:budgetme/features/transactions/data/expense_validation.dart';
import 'package:budgetme/features/transactions/data/money_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Add income / expense form. Local only: Save hands an [ExpenseDraft] to the [expenseDraftSinkProvider] (in-memory
/// today; the real API repository later).
class AddExpensePage extends ConsumerStatefulWidget {
  const AddExpensePage({super.key});

  @override
  ConsumerState<AddExpensePage> createState() => _AddExpensePageState();
}

class _AddExpensePageState extends ConsumerState<AddExpensePage> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _note = TextEditingController();

  late final DateTime _today;
  late DateTime _date;
  late List<MockPlan> _plans;
  late MockPlan _plan;
  MoneyEntryType _type = MoneyEntryType.expense;
  MockCategory? _category;
  bool _recurring = false;
  RecurrenceFrequency _frequency = RecurrenceFrequency.monthly;
  bool _touched = false;
  bool _saving = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    final now = ref.read(clockProvider)();
    _today = DateTime(now.year, now.month, now.day);
    _date = _today;
    _plans = mockPlansFor(now, monthYear(now));
    _plan = _plans.first;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _amount.text.trim().isNotEmpty ||
      _note.text.trim().isNotEmpty ||
      _category != null ||
      _type != MoneyEntryType.expense ||
      _date != _today ||
      _plan != _plans.first ||
      _recurring;

  String? get _amountError => validateAmount(_amount.text);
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

  void _leave() {
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.canPop()) {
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
      firstDate: DateTime(_today.year - 5),
      lastDate: DateTime(_today.year + 1, _today.month, _today.day),
    );
    if (picked != null) {
      setState(() => _date = picked);
      _markTouched();
    }
  }

  Future<void> _pickPlan() async {
    final picked = await showModalBottomSheet<MockPlan>(
      context: context,
      backgroundColor: context.bm.surfaceHigh,
      showDragHandle: true,
      builder: (ctx) => _PickerSheet<MockPlan>(
        title: 'Select budget plan',
        items: _plans,
        labelOf: (p) => p.name,
        iconOf: (_) => Icons.bar_chart_rounded,
        colorOf: (_) => context.bm.accent,
        selected: _plan,
      ),
    );
    if (picked != null) {
      setState(() => _plan = picked);
      _markTouched();
    }
  }

  void _setType(MoneyEntryType type) {
    if (type == _type) return;
    setState(() {
      _type = type;
      if (_category?.type != type) _category = null;
    });
    _markTouched();
  }

  Future<void> _save() async {
    if (!_valid || _saving) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    final note = _note.text.trim();
    try {
      await ref.read(expenseDraftSinkProvider).submit(
            ExpenseDraft(
              type: _type,
              amount: parseMoneyInput(_amount.text)!,
              category: _category!,
              date: _date,
              plan: _plan,
              note: note.isEmpty ? null : note,
              recurring: _recurring,
              frequency: _recurring ? _frequency : null,
            ),
          );
    } catch (error) {
      if (mounted) setState(() => _saving = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(apiErrorMessage(error))));
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('${_type.label} saved')));
    if (mounted) _leave();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final isExpense = _type == MoneyEntryType.expense;
    final showErrors = _touched;
    final amountError = showErrors ? _amountError : null;
    final categoryError =
        showErrors && _category == null ? 'Select a category' : null;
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
              title: isExpense ? 'Add Expense' : 'Add Income',
              subtitle: monthYear(now),
              showBack: true,
              backIcon: Icons.close_rounded,
              backTooltip: 'Close',
              onBack: _requestClose,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _TypeToggle(type: _type, onChanged: _setType),
                    const SizedBox(height: 16),
                    _AmountCard(
                      controller: _amount,
                      errorText: amountError,
                      onChanged: (_) {
                        _markTouched();
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 16),
                    _CategoryTiles(
                      categories: mockCategoriesFor(_type),
                      selected: _category,
                      errorText: categoryError,
                      onSelected: (c) {
                        setState(() => _category = c);
                        _markTouched();
                      },
                    ),
                    const SizedBox(height: 12),
                    _PickerField(
                      label: 'Date',
                      icon: Icons.calendar_month_rounded,
                      value: _dateLabel(now),
                      onTap: _pickDate,
                    ),
                    const SizedBox(height: 12),
                    _PickerField(
                      label: 'Budget plan',
                      icon: Icons.bar_chart_rounded,
                      value: _plan.name,
                      onTap: _pickPlan,
                    ),
                    const SizedBox(height: 12),
                    _NoteField(
                      controller: _note,
                      errorText: _noteError,
                      onChanged: (_) {
                        _markTouched();
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 16),
                    _RecurringCard(
                      recurring: _recurring,
                      frequency: _frequency,
                      onRecurring: (v) {
                        setState(() => _recurring = v);
                        _markTouched();
                      },
                      onFrequency: (f) => setState(() => _frequency = f),
                    ),
                    const SizedBox(height: 10),
                    BmTap(
                      label: 'Attach receipt',
                      onTap: () => showComingSoon(context, 'Receipt upload'),
                      child: const SizedBox(
                        width: double.infinity,
                        child: _ActionBox(
                          icon: Icons.camera_alt_rounded,
                          label: 'Attach receipt',
                        ),
                      ),
                    ),
                    if (isExpense && _category != null) ...<Widget>[
                      const SizedBox(height: 16),
                      _BudgetWarning(
                        category: _category!,
                        amount: parseMoneyInput(_amount.text) ?? 0,
                      ),
                    ],
                    const SizedBox(height: 20),
                    BmButton(
                      label: _saving
                          ? 'Saving...'
                          : (isExpense ? 'Save Expense' : 'Save Income'),
                      onPressed: _valid && !_saving ? _save : null,
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeToggle extends StatelessWidget {
  const _TypeToggle({required this.type, required this.onChanged});

  final MoneyEntryType type;
  final ValueChanged<MoneyEntryType> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.bm.field,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _ToggleItem(
              label: 'Income',
              selected: type == MoneyEntryType.income,
              onTap: () => onChanged(MoneyEntryType.income),
            ),
          ),
          Expanded(
            child: _ToggleItem(
              label: 'Expense',
              selected: type == MoneyEntryType.expense,
              onTap: () => onChanged(MoneyEntryType.expense),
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
  });

  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.bm.brand.withValues(alpha: 0.16),
        border: Border.all(color: context.bm.brand.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: <Widget>[
            Text('Amount',
                style: TextStyle(
                    color: context.bm.accent, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            TextField(
              controller: controller,
              onChanged: onChanged,
              textAlign: TextAlign.center,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                LengthLimitingTextInputFormatter(16),
              ],
              style: TextStyle(
                color: context.bm.textPrimary,
                fontSize: 36,
                fontWeight: FontWeight.w900,
              ),
              decoration: InputDecoration(
                labelText: 'Amount in rupees',
                floatingLabelBehavior: FloatingLabelBehavior.never,
                hintText: '0',
                prefixText: '$rupeeSymbol ',
                prefixStyle: TextStyle(
                  color: context.bm.textPrimary,
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                ),
                errorText: errorText,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
              ),
            ),
          ],
        ),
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
            child: BmCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              child: Row(
                children: <Widget>[
                  Icon(icon, color: context.bm.textTertiary, size: 18),
                  const SizedBox(width: 10),
                  Expanded(child: Text(value, style: context.bmText.body)),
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
        TextField(
          controller: controller,
          onChanged: onChanged,
          maxLines: 2,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          style: context.bmText.body.copyWith(color: context.bm.textPrimary),
          decoration: InputDecoration(
            labelText: 'Description',
            floatingLabelBehavior: FloatingLabelBehavior.never,
            hintText: 'e.g. Dinner with friends',
            prefixIcon: Icon(Icons.edit_rounded,
                color: context.bm.textTertiary, size: 18),
            counterText: '${controller.text.length}/$maxNoteLength',
            counterStyle: context.bmText.caption,
            errorText: errorText,
          ),
        ),
      ],
    );
  }
}

class _RecurringCard extends StatelessWidget {
  const _RecurringCard({
    required this.recurring,
    required this.frequency,
    required this.onRecurring,
    required this.onFrequency,
  });

  final bool recurring;
  final RecurrenceFrequency frequency;
  final ValueChanged<bool> onRecurring;
  final ValueChanged<RecurrenceFrequency> onFrequency;

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.refresh_rounded, color: context.bm.accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Recurring', style: context.bmText.body),
              ),
              MergeSemantics(
                child: Semantics(
                  label: 'Recurring',
                  child: Switch(
                    value: recurring,
                    onChanged: onRecurring,
                    activeThumbColor: context.bm.brand,
                  ),
                ),
              ),
            ],
          ),
          if (recurring) ...<Widget>[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final f in RecurrenceFrequency.values)
                  ChoiceChip(
                    label: Text(f.label),
                    selected: f == frequency,
                    onSelected: (_) => onFrequency(f),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionBox extends StatelessWidget {
  const _ActionBox({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, color: context.bm.accent, size: 20),
          const SizedBox(width: 8),
          Text(label, style: context.bmText.body),
        ],
      ),
    );
  }
}

class _BudgetWarning extends StatelessWidget {
  const _BudgetWarning({required this.category, required this.amount});

  final MockCategory category;
  final double amount;

  @override
  Widget build(BuildContext context) {
    if (category.budget <= 0) return const SizedBox.shrink();
    final percent = ((category.spent + amount) / category.budget * 100).round();
    final over = percent >= 90;
    final color = over ? context.bm.danger : context.bm.success;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.22)),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: <Widget>[
            Icon(
              over ? Icons.warning_amber_rounded : Icons.check_circle_outline,
              color: over ? context.bm.dangerText : context.bm.successText,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'After this expense, ${category.name} will reach $percent% of its ${formatInr(category.budget)} budget.',
                style: context.bmText.caption,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerSheet<T> extends StatelessWidget {
  const _PickerSheet({
    required this.title,
    required this.items,
    required this.labelOf,
    required this.iconOf,
    required this.colorOf,
    required this.selected,
  });

  final String title;
  final List<T> items;
  final String Function(T) labelOf;
  final IconData Function(T) iconOf;
  final Color Function(T) colorOf;
  final T? selected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(title, style: context.bmText.pageTitle),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: <Widget>[
                for (final item in items)
                  ListTile(
                    leading: Icon(iconOf(item), color: colorOf(item)),
                    title: Text(labelOf(item),
                        style: TextStyle(color: context.bm.textPrimary)),
                    trailing: item == selected
                        ? Icon(Icons.check_rounded, color: context.bm.accent)
                        : null,
                    selected: item == selected,
                    onTap: () => Navigator.of(context).pop(item),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Category tiles as a radio group (UX-THEME-9): selected = ring + check badge + cardHigh.
class _CategoryTiles extends StatelessWidget {
  const _CategoryTiles({
    required this.categories,
    required this.selected,
    required this.onSelected,
    this.errorText,
  });

  final List<MockCategory> categories;
  final MockCategory? selected;
  final ValueChanged<MockCategory> onSelected;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Category', style: context.bmText.label),
        const SizedBox(height: 6),
        Semantics(
          container: true,
          label: 'Category',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final cat in categories)
                _tile(context, c, cat, cat == selected),
            ],
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Row(
              children: <Widget>[
                Icon(Icons.error_outline_rounded,
                    size: 14, color: c.dangerText),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    errorText!,
                    style: TextStyle(color: c.dangerText, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _tile(BuildContext context, BmColors c, MockCategory cat, bool on) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: on,
      child: BmTap(
        label: cat.name,
        onTap: () => onSelected(cat),
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 72,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: on
                          ? c.cardHigh
                          : c.tone(cat.tone).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: on ? c.accentText : c.border,
                        width: on ? 2 : 1,
                      ),
                    ),
                    child: Icon(cat.icon, color: c.glyph(cat.tone), size: 22),
                  ),
                  if (on)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: c.accentText,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.check_rounded,
                            size: 12, color: c.background),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                cat.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: on ? c.textPrimary : c.textSecondary,
                  fontSize: 11,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
