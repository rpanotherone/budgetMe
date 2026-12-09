import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/notifications/application/notifications_providers.dart';
import 'package:spenticals/features/rules/application/rules_providers.dart';
import 'package:spenticals/features/rules/data/rules_repository.dart';
import 'package:spenticals/features/transactions/presentation/widgets/transaction_actions.dart';

class RuleFormPage extends ConsumerStatefulWidget {
  const RuleFormPage({super.key});

  @override
  ConsumerState<RuleFormPage> createState() => _RuleFormPageState();
}

class _RuleFormPageState extends ConsumerState<RuleFormPage> {
  final _keyword = TextEditingController();
  final _amount = TextEditingController();
  RuleKind _kind = RuleKind.keyword;
  CategoryType _type = CategoryType.expense;
  Category? _category;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _keyword.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final group = await ref.read(currentGroupProvider.future);
    if (!mounted) return;
    final picked = await showCategoryPicker(context, groupId: group.id, type: _type, selectedId: _category?.id);
    if (picked != null && mounted) setState(() => _category = picked);
  }

  Future<void> _save() async {
    RuleDraft? draft;
    String? problem;
    if (_kind == RuleKind.keyword) {
      if (_keyword.text.trim().isEmpty) {
        problem = 'Enter the word to look for.';
      } else if (_category == null) {
        problem = 'Choose a category.';
      } else {
        draft = RuleDraft.keyword(_keyword.text, _category!.id);
      }
    } else {
      final paise = parsePaise(_amount.text);
      if (paise == null || paise <= 0) {
        problem = 'Enter an amount greater than 0.';
      } else {
        draft = RuleDraft.large(paise);
      }
    }
    if (draft == null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final group = await ref.read(currentGroupProvider.future);
      await ref.read(rulesRepositoryProvider).create(group.id, draft);
      ref.invalidate(rulesProvider);
      ref.invalidate(notificationsProvider);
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
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Add rule', showBack: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                DropdownButtonFormField<RuleKind>(
                  initialValue: _kind,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Rule'),
                  items: const <DropdownMenuItem<RuleKind>>[
                    DropdownMenuItem<RuleKind>(value: RuleKind.keyword, child: Text('A word picks the category')),
                    DropdownMenuItem<RuleKind>(value: RuleKind.large, child: Text('Tell me about large expenses')),
                  ],
                  onChanged: (v) => setState(() {
                    _kind = v ?? _kind;
                    _error = null;
                  }),
                ),
                const SizedBox(height: 12),
                if (_kind == RuleKind.keyword) ...<Widget>[
                  BmTextField(label: 'Word in the note', hint: 'swiggy, rent…', controller: _keyword),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<CategoryType>(
                    initialValue: _type,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'For'),
                    items: const <DropdownMenuItem<CategoryType>>[
                      DropdownMenuItem<CategoryType>(value: CategoryType.expense, child: Text('Expenses')),
                      DropdownMenuItem<CategoryType>(value: CategoryType.income, child: Text('Income')),
                    ],
                    onChanged: (v) => setState(() {
                      _type = v ?? _type;
                      if (_category?.type != _type) _category = null;
                    }),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                      onPressed: _pick,
                      child: Text(_category == null ? 'Choose category' : 'Category: ${_category!.name}')),
                ] else
                  BmTextField(
                      label: 'Expense over',
                      hint: '0.00',
                      prefixText: '₹ ',
                      controller: _amount,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true)),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: bm.dangerText), semanticsLabel: 'Error: $_error'),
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
