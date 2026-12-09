import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/v2/bm_choice.dart';
import 'package:spenticals/features/categories/application/categories_providers.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/recurring/application/recurring_providers.dart';
import 'package:spenticals/features/recurring/data/recurrence.dart';
import 'package:spenticals/features/recurring/data/recurring_repository.dart';

/// Add a recurring item: type, amount, category, how often, from when (and until when, if it ends).
class RecurringFormPage extends ConsumerStatefulWidget {
  const RecurringFormPage({super.key});

  @override
  ConsumerState<RecurringFormPage> createState() => _RecurringFormPageState();
}

class _RecurringFormPageState extends ConsumerState<RecurringFormPage> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  CategoryType _type = CategoryType.expense;
  String? _categoryId;
  Frequency _frequency = Frequency.monthly;
  DateTime? _start;
  DateTime? _end;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  String _label(DateTime? d, String empty) =>
      d == null ? empty : '${d.day}/${d.month}/${d.year}';

  Future<void> _pick(bool start) async {
    final now = ref.read(clockProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: (start ? _start : _end) ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 30),
    );
    if (picked != null) setState(() => start ? _start = picked : _end = picked);
  }

  Future<void> _save() async {
    final paise = parsePaise(_amount.text);
    if (paise == null || paise <= 0) {
      setState(() => _error = 'Enter an amount more than 0.');
      return;
    }
    if (_categoryId == null) {
      setState(() => _error = 'Choose a category.');
      return;
    }
    final start = _start ?? ref.read(clockProvider)();
    if (_end != null && _end!.isBefore(start)) {
      setState(() => _error = 'The end date must not be before the start date.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final group = await ref.read(currentGroupProvider.future);
      await ref.read(recurringRepositoryProvider).create(group.id,
          type: _type,
          amountPaise: paise,
          categoryId: _categoryId!,
          frequency: _frequency,
          startDate: start,
          endDate: _end,
          description: _note.text);
      ref.invalidate(recurringRulesProvider);
      // What already came due (a start date in the past) is added now.
      ref.invalidate(recurringCatchUpProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    final group = ref.watch(currentGroupProvider).valueOrNull;
    final cats = group == null
        ? null
        : ref.watch(categoryListProvider(CategoriesQuery(groupId: group.id, type: _type))).valueOrNull;
    final options = <Category>[
      if (cats != null)
        for (final c in cats.categories) ...<Category>[c, ...c.children],
    ];
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Add recurring item', showBack: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                BmSegmented(
                  items: const <String>['Expense', 'Income'],
                  selected: _type == CategoryType.expense ? 0 : 1,
                  onChanged: (i) => setState(() {
                    _type = i == 0 ? CategoryType.expense : CategoryType.income;
                    _categoryId = null;
                  }),
                ),
                const SizedBox(height: 16),
                BmTextField(
                  label: 'Amount',
                  hint: '0.00',
                  prefixText: '₹ ',
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey<CategoryType>(_type),
                  initialValue: _categoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: <DropdownMenuItem<String>>[
                    for (final c in options)
                      DropdownMenuItem<String>(
                          value: c.id, child: Text(c.parentId == null ? c.name : '   ${c.name}')),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<Frequency>(
                  initialValue: _frequency,
                  decoration: const InputDecoration(labelText: 'Repeats'),
                  items: <DropdownMenuItem<Frequency>>[
                    for (final f in Frequency.values) DropdownMenuItem<Frequency>(value: f, child: Text(f.label)),
                  ],
                  onChanged: (v) => setState(() => _frequency = v ?? _frequency),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pick(true),
                        child: Text('Starts: ${_label(_start, 'today')}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pick(false),
                        child: Text('Ends: ${_label(_end, 'never')}'),
                      ),
                    ),
                  ],
                ),
                if (_end != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(onPressed: () => setState(() => _end = null), child: const Text('Never ends')),
                  ),
                const SizedBox(height: 12),
                BmTextField(label: 'Note (optional)', hint: 'Rent, Netflix…', controller: _note),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: bm.danger), semanticsLabel: 'Error: $_error'),
                ],
                const SizedBox(height: 20),
                BmButton(label: 'Save', loading: _saving, onPressed: _saving ? null : _save),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
