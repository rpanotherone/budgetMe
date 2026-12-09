import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:spenticals/features/icons/presentation/widgets/category_visuals.dart';
import 'package:spenticals/features/receipts/presentation/widgets/receipt_widgets.dart';
import 'package:spenticals/features/transactions/application/transactions_providers.dart';
import 'package:spenticals/features/transactions/data/expense_validation.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';
import 'package:spenticals/features/transactions/presentation/widgets/transaction_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens the detail sheet of [txn]: the facts of the row, and (only when `canModify`) Edit and Delete. A VIEWER, or
/// an EDITOR looking at someone else's row, sees no edit controls.
Future<void> showTransactionSheet(BuildContext context, Transaction txn) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.bm.surfaceHigh,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => TransactionSheet(txn: txn),
  );
}

class TransactionSheet extends ConsumerStatefulWidget {
  const TransactionSheet({required this.txn, super.key});

  final Transaction txn;

  @override
  ConsumerState<TransactionSheet> createState() => _TransactionSheetState();
}

class _TransactionSheetState extends ConsumerState<TransactionSheet> {
  bool _editing = false;
  bool _busy = false;
  bool _submitted = false;

  late final TextEditingController _amount;
  late final TextEditingController _note;
  late DateTime _date;
  late String _categoryId;
  late String _categoryName;
  String? _categoryIcon;
  String? _categoryColor;

  Transaction get _t => widget.txn;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(text: paiseToInputText(_t.amountPaise));
    _note = TextEditingController(text: _t.description ?? '');
    _date = _t.date;
    _categoryId = _t.categoryId;
    _categoryName = _t.categoryName;
    _categoryIcon = _t.categoryIcon;
    _categoryColor = _t.categoryColor;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  String? get _amountError {
    final e = validateAmount(_amount.text);
    if (e == 'Enter an amount' || e == 'Amount must be greater than 0') {
      return 'Enter an amount greater than ${rupeeSymbol}0.';
    }
    return e;
  }

  void _close() {
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _pickCategory() async {
    final picked = await showCategoryPicker(
      context,
      groupId: _t.groupId,
      type: _t.type,
      selectedId: _categoryId,
    );
    if (picked != null) {
      setState(() {
        _categoryId = picked.id;
        _categoryName = picked.name;
        _categoryIcon = picked.icon;
        _categoryColor = picked.color;
      });
    }
  }

  Future<void> _pickDate() async {
    final now = ref.read(clockProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (picked != null) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day));
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_amountError != null || validateNote(_note.text) != null) {
      setState(() => _submitted = true);
      return;
    }
    final newAmount = parsePaise(_amount.text)!;
    final newNote = _note.text.trim();
    final amountChanged = newAmount != _t.amountPaise;
    final categoryChanged = _categoryId != _t.categoryId;
    final dateChanged = _date != _t.date;
    final noteChanged = newNote != (_t.description ?? '').trim();
    if (!amountChanged && !categoryChanged && !dateChanged && !noteChanged) {
      showGroupSnack(context, 'No changes to save.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(transactionsRepositoryProvider).update(
            _t.groupId,
            _t.id,
            version: _t.version,
            amountPaise: amountChanged ? newAmount : null,
            categoryId: categoryChanged ? _categoryId : null,
            date: dateChanged ? _date : null,
            // A blank string clears the description on the server.
            description: noteChanged ? newNote : null,
          );
    } catch (error) {
      if (mounted) setState(() => _busy = false);
      if (!mounted) return;
      final outcome = await reportTransactionFailure(context, ref, error);
      if (outcome != TransactionFailureOutcome.other &&
          outcome != TransactionFailureOutcome.categoryProblem) {
        _close();
      }
      return;
    }
    refreshTransactions(ref);
    if (!mounted) return;
    showGroupSnack(context, 'Transaction updated');
    _close();
  }

  Future<void> _delete() async {
    if (_busy) return;
    final ok = await confirmGroupAction(
      context,
      title: 'Delete this transaction?',
      message:
          '${formatPaise(_t.amountPaise)} in ${_t.categoryName} will be removed from Activity and from the budget spend.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(transactionsRepositoryProvider).delete(_t.groupId, _t.id);
    } catch (error) {
      if (mounted) setState(() => _busy = false);
      if (!mounted) return;
      final outcome = await reportTransactionFailure(context, ref, error);
      if (outcome != TransactionFailureOutcome.other) _close();
      return;
    }
    refreshTransactions(ref);
    if (!mounted) return;
    showGroupSnack(context, 'Transaction deleted');
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + inset),
        child: _editing ? _editForm(context) : _details(context),
      ),
    );
  }

  Widget _details(BuildContext context) {
    final c = context.bm;
    final amount = formatPaise(_t.signedPaise, showPlus: _t.isIncome);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            CategoryGlyph(
                icon: _t.categoryIcon, color: _t.categoryColor, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(_t.title,
                    style: context.bmText.pageTitle,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          amount,
          style: TextStyle(
            color: _t.isIncome ? c.successText : c.dangerText,
            fontSize: 28,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 12),
        _fact(context, 'Type', _t.type.label),
        _fact(context, 'Category', _t.categoryName),
        _fact(context, 'Date', dayMonthYear(_t.date)),
        if ((_t.description ?? '').trim().isNotEmpty)
          _fact(context, 'Description', _t.description!.trim()),
        if (_t.createdByName != null)
          _fact(context, 'Added by', _t.createdByName!),
        ReceiptSection(groupId: _t.groupId, transactionId: _t.id, canModify: _t.canModify),
        const SizedBox(height: 16),
        if (_t.canModify) ...<Widget>[
          BmButton(
            label: 'Edit',
            onPressed: _busy ? null : () => setState(() => _editing = true),
          ),
          const SizedBox(height: 8),
          BmButton(
            label: 'Delete',
            variant: BmButtonVariant.secondary,
            onPressed: _busy ? null : _delete,
          ),
        ] else
          BmButton(
            label: 'Close',
            variant: BmButtonVariant.secondary,
            onPressed: _close,
          ),
      ],
    );
  }

  Widget _fact(BuildContext context, String label, String value) {
    final c = context.bm;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Semantics(
        container: true,
        label: '$label: $value',
        excludeSemantics: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 96,
              child: Text(label,
                  style:
                      context.bmText.caption.copyWith(color: c.textSecondary)),
            ),
            Expanded(
              child: Text(value,
                  style: context.bmText.body.copyWith(color: c.textPrimary)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _editForm(BuildContext context) {
    final c = context.bm;
    final amountError = _submitted ? _amountError : null;
    final noteError = validateNote(_note.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text('Edit ${_t.type.label.toLowerCase()}',
              style: context.bmText.pageTitle),
        ),
        const SizedBox(height: 12),
        Text('Amount in rupees', style: context.bmText.label),
        const SizedBox(height: 6),
        TextField(
          controller: _amount,
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            LengthLimitingTextInputFormatter(16),
          ],
          style: context.bmText.body.copyWith(color: c.textPrimary),
          decoration: InputDecoration(
            hintText: '0',
            prefixText: '$rupeeSymbol ',
            errorText: amountError,
          ),
        ),
        const SizedBox(height: 12),
        Text('Category', style: context.bmText.label),
        const SizedBox(height: 6),
        BmTap(
          label: 'Category: $_categoryName',
          onTap: _pickCategory,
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
                  CategoryGlyph(
                      icon: _categoryIcon, color: _categoryColor, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(_categoryName,
                        style:
                            context.bmText.body.copyWith(color: c.textPrimary)),
                  ),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      color: c.textTertiary),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('Date', style: context.bmText.label),
        const SizedBox(height: 6),
        BmTap(
          label: 'Date: ${dayMonthYear(_date)}',
          onTap: _pickDate,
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
                  Icon(Icons.calendar_month_rounded,
                      color: c.textTertiary, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(dayMonthYear(_date),
                        style:
                            context.bmText.body.copyWith(color: c.textPrimary)),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('Description (optional)', style: context.bmText.label),
        const SizedBox(height: 6),
        Semantics(
          label: 'Description',
          child: TextField(
            controller: _note,
            onChanged: (_) => setState(() {}),
            maxLines: 1,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.deny(
                  RegExp(r'[\u0000-\u001F\u007F]')),
            ],
            style: context.bmText.body.copyWith(color: c.textPrimary),
            decoration: InputDecoration(
              hintText: 'What was it for? (optional)',
              counterText: '${_note.text.length}/$maxNoteLength',
              counterStyle: context.bmText.caption,
              errorText: noteError,
            ),
          ),
        ),
        const SizedBox(height: 16),
        BmButton(
          label: _busy ? 'Saving...' : 'Save changes',
          onPressed: _busy ? null : _save,
        ),
        const SizedBox(height: 8),
        BmButton(
          label: 'Cancel',
          variant: BmButtonVariant.secondary,
          onPressed: _busy ? null : () => setState(() => _editing = false),
        ),
      ],
    );
  }
}
