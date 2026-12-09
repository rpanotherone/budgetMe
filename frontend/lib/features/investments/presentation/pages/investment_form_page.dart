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
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/investments/application/investments_providers.dart';
import 'package:spenticals/features/investments/data/investments_repository.dart';

class InvestmentFormPage extends ConsumerStatefulWidget {
  const InvestmentFormPage({super.key});

  @override
  ConsumerState<InvestmentFormPage> createState() => _InvestmentFormPageState();
}

class _InvestmentFormPageState extends ConsumerState<InvestmentFormPage> {
  final _name = TextEditingController();
  final _invested = TextEditingController();
  final _current = TextEditingController();
  final _note = TextEditingController();
  InvestmentType _type = InvestmentType.mf;
  DateTime? _start;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in <TextEditingController>[_name, _invested, _current, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final now = ref.read(clockProvider)();
    final picked = await showDatePicker(
        context: context, initialDate: _start ?? now, firstDate: DateTime(1950), lastDate: now);
    if (picked != null) setState(() => _start = picked);
  }

  Future<void> _save() async {
    final invested = parsePaise(_invested.text);
    final current = _current.text.trim().isEmpty ? null : parsePaise(_current.text);
    String? problem;
    if (_name.text.trim().isEmpty) {
      problem = 'Enter a name.';
    } else if (invested == null || invested <= 0) {
      problem = 'Enter what you put in.';
    } else if (_current.text.trim().isNotEmpty && (current == null || current < 0)) {
      problem = 'The current value must be 0 or more.';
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
      await ref.read(investmentsRepositoryProvider).create(
          group.id,
          HoldingDraft(
            name: _name.text,
            type: _type,
            investedPaise: invested!,
            currentPaise: current,
            startDate: _start ?? ref.read(clockProvider)(),
            note: _note.text,
          ));
      ref.invalidate(portfolioProvider);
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
    const money = TextInputType.numberWithOptions(decimal: true);
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Add investment', showBack: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                BmTextField(label: 'Name', hint: 'Index fund, PPF…', controller: _name),
                const SizedBox(height: 12),
                DropdownButtonFormField<InvestmentType>(
                  initialValue: _type,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: <DropdownMenuItem<InvestmentType>>[
                    for (final t in InvestmentType.values) DropdownMenuItem<InvestmentType>(value: t, child: Text(t.label)),
                  ],
                  onChanged: (v) => setState(() => _type = v ?? _type),
                ),
                const SizedBox(height: 12),
                BmTextField(
                    label: 'Amount put in', hint: '0.00', prefixText: '₹ ', controller: _invested, keyboardType: money),
                const SizedBox(height: 12),
                BmTextField(
                    label: 'Value now (optional)',
                    hint: '0.00',
                    prefixText: '₹ ',
                    controller: _current,
                    keyboardType: money),
                const SizedBox(height: 12),
                OutlinedButton(
                    onPressed: _pick,
                    child: Text(_start == null ? 'Date: today' : 'Date: ${_start!.day}/${_start!.month}/${_start!.year}')),
                const SizedBox(height: 12),
                BmTextField(label: 'Note (optional)', hint: '', controller: _note),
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
