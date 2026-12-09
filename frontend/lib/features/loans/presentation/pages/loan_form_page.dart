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
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/loans/application/loans_providers.dart';
import 'package:spenticals/features/loans/data/loan_models.dart';
import 'package:spenticals/features/loans/data/loans_repository.dart';

class LoanFormPage extends ConsumerStatefulWidget {
  const LoanFormPage({super.key});

  @override
  ConsumerState<LoanFormPage> createState() => _LoanFormPageState();
}

class _LoanFormPageState extends ConsumerState<LoanFormPage> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _rate = TextEditingController();
  final _emi = TextEditingController();
  final _note = TextEditingController();
  LoanDirection _direction = LoanDirection.borrowed;
  DateTime? _start;
  DateTime? _due;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in <TextEditingController>[_name, _amount, _rate, _emi, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final now = ref.read(clockProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: (start ? _start : _due) ?? now,
      firstDate: DateTime(1990),
      lastDate: DateTime(now.year + 40),
    );
    if (picked != null) setState(() => start ? _start = picked : _due = picked);
  }

  Future<void> _save() async {
    final paise = parsePaise(_amount.text);
    final emi = _emi.text.trim().isEmpty ? null : parsePaise(_emi.text);
    final rate = _rate.text.trim().isEmpty ? null : double.tryParse(_rate.text.trim());
    String? problem;
    if (_name.text.trim().isEmpty) {
      problem = 'Enter who it is with.';
    } else if (paise == null || paise <= 0) {
      problem = 'Enter an amount more than 0.';
    } else if (_emi.text.trim().isNotEmpty && (emi == null || emi <= 0)) {
      problem = 'The monthly instalment must be more than 0.';
    } else if (_rate.text.trim().isNotEmpty && (rate == null || rate < 0 || rate > 100)) {
      problem = 'Interest must be between 0 and 100.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final group = await ref.read(currentGroupProvider.future);
      await ref.read(loansRepositoryProvider).create(
          group.id,
          LoanDraft(
            direction: _direction,
            name: _name.text,
            principalPaise: paise!,
            startDate: _start ?? ref.read(clockProvider)(),
            dueDate: _due,
            emiPaise: emi,
            interestRate: rate,
            note: _note.text,
          ));
      ref.invalidate(loansProvider);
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

  String _label(DateTime? d, String empty) => d == null ? empty : '${d.day}/${d.month}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Add loan', showBack: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                BmSegmented(
                  items: const <String>['I borrowed', 'I lent'],
                  selected: _direction == LoanDirection.borrowed ? 0 : 1,
                  onChanged: (i) =>
                      setState(() => _direction = i == 0 ? LoanDirection.borrowed : LoanDirection.lent),
                ),
                const SizedBox(height: 16),
                BmTextField(label: 'Name', hint: 'Bank or person', controller: _name),
                const SizedBox(height: 12),
                BmTextField(
                    label: 'Amount',
                    hint: '0.00',
                    prefixText: '₹ ',
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true)),
                const SizedBox(height: 12),
                BmTextField(
                    label: 'Monthly instalment (optional)',
                    hint: '0.00',
                    prefixText: '₹ ',
                    controller: _emi,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true)),
                const SizedBox(height: 12),
                BmTextField(
                    label: 'Interest % a year (optional)',
                    hint: '0',
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true)),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                        child: OutlinedButton(
                            onPressed: () => _pick(true), child: Text('Date: ${_label(_start, 'today')}'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: OutlinedButton(
                            onPressed: () => _pick(false), child: Text('Due: ${_label(_due, 'none')}'))),
                  ],
                ),
                const SizedBox(height: 12),
                BmTextField(label: 'Note (optional)', hint: 'What it was for', controller: _note),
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
