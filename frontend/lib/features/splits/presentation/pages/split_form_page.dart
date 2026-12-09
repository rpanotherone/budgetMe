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
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/splits/application/splits_providers.dart';
import 'package:spenticals/features/splits/data/splits_repository.dart';

class SplitFormPage extends ConsumerStatefulWidget {
  const SplitFormPage({required this.groupId, super.key});

  final String groupId;

  @override
  ConsumerState<SplitFormPage> createState() => _SplitFormPageState();
}

class _SplitFormPageState extends ConsumerState<SplitFormPage> {
  final _what = TextEditingController();
  final _amount = TextEditingController();
  final Map<String, TextEditingController> _values = <String, TextEditingController>{};
  final Set<String> _left = <String>{};
  SplitMode _mode = SplitMode.equal;
  String? _paidBy;
  DateTime? _date;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _what.dispose();
    _amount.dispose();
    for (final c in _values.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _value(String userId) => _values.putIfAbsent(userId, TextEditingController.new);

  Future<void> _pickDate() async {
    final now = ref.read(clockProvider)();
    final picked =
        await showDatePicker(context: context, initialDate: _date ?? now, firstDate: DateTime(2000), lastDate: now);
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save(List<GroupMember> members, String paidBy) async {
    final total = parsePaise(_amount.text);
    final people = <String>[
      for (final m in members)
        if (!_left.contains(m.userId)) m.userId,
    ];
    final shares = <String, int>{
      for (final id in people) id: _mode == SplitMode.equal ? 0 : parsePaise(_value(id).text) ?? 0,
    };
    String? problem;
    if (_what.text.trim().isEmpty) {
      problem = 'Say what it was for.';
    } else if (total == null || total <= 0) {
      problem = 'Enter the amount.';
    } else if (people.isEmpty) {
      problem = 'Choose who shares it.';
    } else if (_mode == SplitMode.exact && shares.values.fold(0, (a, b) => a + b) != total) {
      problem = 'The amounts must add up to ${formatPaise(total)}.';
    } else if (_mode == SplitMode.percent && shares.values.fold(0, (a, b) => a + b) != 10000) {
      problem = 'The percentages must add up to 100.';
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
      await ref.read(splitsRepositoryProvider).add(
          widget.groupId,
          SplitDraft(
            description: _what.text,
            paise: total!,
            date: _date ?? ref.read(clockProvider)(),
            paidBy: paidBy,
            mode: _mode,
            shares: shares,
          ));
      ref.invalidate(splitsProvider(widget.groupId));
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
    final members = ref.watch(groupMembersProvider(widget.groupId));
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Split an expense', showBack: true),
          Expanded(
            child: AsyncValueView<List<GroupMember>>(
              value: members,
              onRetry: () => ref.invalidate(groupMembersProvider(widget.groupId)),
              data: _form,
            ),
          ),
        ],
      ),
    );
  }

  Widget _form(List<GroupMember> members) {
    final bm = context.bm;
    final me = ref.watch(currentUserIdProvider);
    String name(GroupMember m) => m.userId == me ? 'You' : m.displayName;
    final paidBy = _paidBy ?? (members.any((m) => m.userId == me) ? me! : members.first.userId);
    final total = parsePaise(_amount.text) ?? 0;
    final sharing = members.where((m) => !_left.contains(m.userId)).length;
    const money = TextInputType.numberWithOptions(decimal: true);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        BmTextField(label: 'What was it', hint: 'Dinner, cab…', controller: _what),
        const SizedBox(height: 12),
        BmTextField(
          label: 'Amount',
          hint: '0.00',
          prefixText: '₹ ',
          controller: _amount,
          keyboardType: money,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: paidBy,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Paid by'),
          items: <DropdownMenuItem<String>>[
            for (final m in members) DropdownMenuItem<String>(value: m.userId, child: Text(name(m))),
          ],
          onChanged: (v) => setState(() => _paidBy = v),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<SplitMode>(
          initialValue: _mode,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Split'),
          items: <DropdownMenuItem<SplitMode>>[
            for (final m in SplitMode.values) DropdownMenuItem<SplitMode>(value: m, child: Text(m.label)),
          ],
          onChanged: (v) => setState(() => _mode = v ?? _mode),
        ),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: _pickDate, child: Text(_date == null ? 'Date: today' : 'Date: ${dayMonthYear(_date!)}')),
        const SizedBox(height: 8),
        for (final m in members) ...<Widget>[
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: !_left.contains(m.userId),
            title: Text(name(m)),
            subtitle: _mode == SplitMode.equal && !_left.contains(m.userId) && total > 0 && sharing > 0
                // Whole paise; the server gives any left over to the first people.
                ? Text('about ${formatPaise(total ~/ sharing)}')
                : null,
            onChanged: (v) => setState(() => v! ? _left.remove(m.userId) : _left.add(m.userId)),
          ),
          if (_mode != SplitMode.equal && !_left.contains(m.userId))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: BmTextField(
                label: _mode == SplitMode.exact ? 'Share of ${name(m)}' : 'Percent for ${name(m)}',
                hint: '0',
                prefixText: _mode == SplitMode.exact ? '₹ ' : null,
                controller: _value(m.userId),
                keyboardType: money,
              ),
            ),
        ],
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: bm.dangerText), semanticsLabel: 'Error: $_error'),
        ],
        const SizedBox(height: 20),
        BmButton(label: 'Save', loading: _saving, onPressed: _saving ? null : () => _save(members, paidBy)),
      ],
    );
  }
}
