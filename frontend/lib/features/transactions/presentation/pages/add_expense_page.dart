import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/formatting/money.dart';
import 'package:budgetme/core/network/api_error_message.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/display/bm_dashed_box.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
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
  const AddExpensePage({this.initialReceipt, super.key});

  /// Receipt capture/upload arrives with the receipts module; until then only previews and tests inject one.
  final ReceiptPlaceholder? initialReceipt;

  @override
  ConsumerState<AddExpensePage> createState() => _AddExpensePageState();
}

/// Largest receipt accepted (UX-THEME-9).
const int maxReceiptBytes = 10 * 1024 * 1024;

/// Placeholder for a picked receipt file (name + size) until the receipts module lands.
class ReceiptPlaceholder {
  const ReceiptPlaceholder(this.name, this.bytes);
  final String name;
  final int bytes;
  bool get tooLarge => bytes > maxReceiptBytes;
  String get sizeLabel => bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).round()} KB';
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
  bool _submitted = false;
  ReceiptPlaceholder? _receipt;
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
    _plans = mockPlansFor(now, monthYear(now));
    _plan = _plans.first;
    _receipt = widget.initialReceipt;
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
      _type != MoneyEntryType.expense ||
      _date != _today ||
      _plan != _plans.first ||
      _recurring ||
      _receipt != null;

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

  Future<void> _pickCategory() async {
    final picked = await showModalBottomSheet<MockCategory>(
      context: context,
      backgroundColor: context.bm.surfaceHigh,
      showDragHandle: true,
      builder: (ctx) => _PickerSheet<MockCategory>(
        title: 'Category',
        items: mockCategoriesFor(_type),
        labelOf: (c) => c.name,
        iconOf: (c) => c.icon,
        colorOf: (c) => ctx.bm.glyph(c.tone),
        selected: _category,
      ),
    );
    if (picked != null) {
      setState(() => _category = picked);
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
    final amountError = _submitted || (_touched && _amount.text.isNotEmpty)
        ? _amountError
        : null;
    final categoryError =
        _submitted && _category == null ? 'Choose a category.' : null;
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
                      impact: isExpense && _category != null
                          ? _BudgetWarning(
                              category: _category!,
                              amount: parseMoneyInput(_amount.text) ?? 0,
                            )
                          : null,
                      controller: _amount,
                      errorText: amountError,
                      focusNode: _amountFocus,
                      onChanged: (_) {
                        _markTouched();
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 16),
                    _CategoryTiles(
                      key: _categoryKey,
                      categories: mockCategoriesFor(_type),
                      selected: _category,
                      errorText: categoryError,
                      onSelected: (c) {
                        setState(() => _category = c);
                        _markTouched();
                      },
                      onMore: _pickCategory,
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
                    const SizedBox(height: 16),
                    _RecurringCard(
                      recurring: _recurring,
                      frequency: _frequency,
                      enabled: !_saving,
                      onRecurring: (v) {
                        setState(() => _recurring = v);
                        _markTouched();
                      },
                      onFrequency: (f) => setState(() => _frequency = f),
                    ),
                    const SizedBox(height: 10),
                    _ReceiptSection(
                      receipt: _receipt,
                      // v2: opens the Receipt screen (mock scan until the receipts module).
                      onAdd: () => context.push('/receipt'),
                      onRemove: () => setState(() => _receipt = null),
                    ),
                    const SizedBox(height: 20),
                    BmButton(
                      label: _saving
                          ? 'Saving...'
                          : (isExpense ? 'Save Expense' : 'Save Income'),
                      onPressed: _saving ? null : _save,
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
              label: 'Expense',
              selected: type == MoneyEntryType.expense,
              onTap: () => onChanged(MoneyEntryType.expense),
            ),
          ),
          Expanded(
            child: _ToggleItem(
              label: 'Income',
              selected: type == MoneyEntryType.income,
              onTap: () => onChanged(MoneyEntryType.income),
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
    this.impact,
  });

  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String> onChanged;
  final FocusNode focusNode;

  /// v2 budget-impact line ("Groceries will be at 86% after this"), shown under the amount.
  final Widget? impact;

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
            if (errorText != null)
              _FieldMessage(errorText!)
            else if (impact != null)
              impact!,
          ],
        ),
      ),
    );
  }
}

/// Inline error: icon + text in dangerText, announced as a live region (UX-THEME-9: role alert, not colour alone).
class _FieldMessage extends StatelessWidget {
  const _FieldMessage(this.message);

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
            maxLines: 2,
            minLines: 1,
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

class _RecurringCard extends StatelessWidget {
  const _RecurringCard({
    required this.recurring,
    required this.frequency,
    required this.onRecurring,
    required this.onFrequency,
    required this.enabled,
  });

  final bool recurring;
  final RecurrenceFrequency frequency;
  final bool enabled;
  final ValueChanged<bool> onRecurring;
  final ValueChanged<RecurrenceFrequency> onFrequency;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final stack = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final toggle = Semantics(
      toggled: recurring,
      child: BmTap(
        label: 'Recurring',
        onTap: enabled ? () => onRecurring(!recurring) : null,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: recurring ? c.cardHigh : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: recurring ? c.accentText : c.borderStrong,
              width: recurring ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(Icons.refresh_rounded,
                  size: 18, color: recurring ? c.accentText : c.textSecondary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Recurring',
                  style: TextStyle(
                    color: recurring ? c.textPrimary : c.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: toggle),
            if (!stack) const Spacer(),
          ],
        ),
        if (recurring) ...<Widget>[
          const SizedBox(height: 10),
          Semantics(
            container: true,
            label: 'Repeats',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final f in RecurrenceFrequency.values)
                  Semantics(
                    inMutuallyExclusiveGroup: true,
                    selected: f == frequency,
                    child: BmTap(
                      label: f.label,
                      onTap: enabled ? () => onFrequency(f) : null,
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 32),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: f == frequency
                              ? c.accent.withValues(alpha: 0.18)
                              : c.field,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: f == frequency
                                ? c.accentText
                                : Colors.transparent,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (f == frequency) ...<Widget>[
                              Icon(Icons.check_rounded,
                                  size: 14, color: c.accentText),
                              const SizedBox(width: 4),
                            ],
                            Text(
                              f.label,
                              style: TextStyle(
                                color: f == frequency
                                    ? c.accentText
                                    : c.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _PickerField(
            label: 'Ends',
            icon: Icons.event_busy_rounded,
            value: 'Never',
            onTap: () => showComingSoon(context, 'Recurrence end date'),
          ),
        ],
      ],
    );
  }
}

/// Receipt placeholder (UX-THEME-9): dashed drop area, attached row with remove (48), error above 10 MB.
class _ReceiptSection extends StatelessWidget {
  const _ReceiptSection({
    required this.receipt,
    required this.onAdd,
    required this.onRemove,
  });

  final ReceiptPlaceholder? receipt;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final r = receipt;
    if (r != null && !r.tooLarge) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: c.card,
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.cardHigh,
                    border: Border.all(color: c.border),
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(Icons.image_outlined,
                        size: 22, color: c.textSecondary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(r.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          )),
                      Text(r.sizeLabel, style: context.bmText.caption),
                    ],
                  ),
                ),
                BmIconAction(
                  icon: Icons.close_rounded,
                  tooltip: 'Remove receipt',
                  onPressed: onRemove,
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        BmTap(
          label: 'Add receipt (photo or PDF)',
          onTap: onAdd,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: SizedBox(
            width: double.infinity,
            child: BmDashedBox(
              color: c.borderStrong,
              radius: AppRadius.md,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
              child: Column(
                children: <Widget>[
                  Icon(Icons.photo_camera_rounded,
                      size: 28, color: c.textTertiary),
                  const SizedBox(height: 4),
                  Text('Add receipt (photo or PDF)',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.textSecondary, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(
                    'Placeholder: capture and upload arrive with the receipts module',
                    textAlign: TextAlign.center,
                    style: context.bmText.caption,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (r != null && r.tooLarge) ...<Widget>[
          const SizedBox(height: 6),
          const _FieldMessage(
              'That file is larger than 10 MB. Choose a smaller photo or PDF.'),
        ],
      ],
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
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              over ? Icons.warning_amber_rounded : Icons.check_circle_outline,
              color: over ? context.bm.dangerText : context.bm.successText,
              size: 16,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '${category.name} will be at $percent% after this',
                style: TextStyle(
                  color: over ? context.bm.dangerText : context.bm.successText,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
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

/// Category tiles as a radio group (UX-THEME-9): 3-column grid of cards, selected = ring + check badge + cardHigh,
/// unselected + error = danger border. Four categories plus "More" (opens the full list) when there are more than four.
class _CategoryTiles extends StatelessWidget {
  const _CategoryTiles({
    required this.categories,
    required this.selected,
    required this.onSelected,
    required this.onMore,
    this.errorText,
    super.key,
  });

  final List<MockCategory> categories;
  final MockCategory? selected;
  final ValueChanged<MockCategory> onSelected;
  final VoidCallback onMore;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    const shown = 7;
    const hasMore = true;
    final visible = categories.take(shown).toList();
    if (selected != null &&
        !visible.contains(selected) &&
        visible.length == shown) {
      visible[shown - 1] = selected!;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Category', style: context.bmText.label),
        const SizedBox(height: 6),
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
                        icon: cat.icon,
                        glyph: c.glyph(cat.tone),
                        tint: c.tone(cat.tone).withValues(alpha: 0.16),
                        on: cat == selected,
                        onTap: () => onSelected(cat),
                      ),
                    ),
                  if (hasMore)
                    SizedBox(
                      width: w,
                      child: _tile(
                        context,
                        c,
                        label: 'More',
                        icon: Icons.more_horiz_rounded,
                        glyph: c.textSecondary,
                        tint: c.field,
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
            child: _FieldMessage(errorText!),
          ),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    BmColors c, {
    required String label,
    required IconData icon,
    required Color glyph,
    required Color tint,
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
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                  child: Icon(icon, color: glyph, size: 20),
                ),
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
