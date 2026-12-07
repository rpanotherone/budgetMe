import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/mock/v2_mock_repositories.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/core/widgets/v2/bm_choice.dart';
import 'package:spenticals/core/widgets/v2/bm_rows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Split expense (design/v2/GroupSplit): expense summary, split mode, member toggles with live shares.
class GroupSplitPage extends ConsumerStatefulWidget {
  const GroupSplitPage({super.key});

  @override
  ConsumerState<GroupSplitPage> createState() => _GroupSplitPageState();
}

class _GroupSplitPageState extends ConsumerState<GroupSplitPage> {
  int _mode = 0;
  Map<String, bool>? _included;

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(splitDraftProvider);
    return BmPage(
      body: AsyncValueView<SplitDraft>(
        value: draft,
        onRetry: () => ref.invalidate(splitDraftProvider),
        data: (d) {
          final included = _included ??= <String, bool>{
            for (final m in d.members) m.name: m.included,
          };
          final count = included.values.where((v) => v).length;
          // Whole-rupee shares; the rounding remainder goes to the first TICKED member so the split balances (R2-2).
          final total = d.amount.round();
          final share = count == 0 ? 0 : total ~/ count;
          final remainder = count == 0 ? 0 : total - share * count;
          final payer = d.members.map((m) => m.name).firstWhere(
              (n) => included[n]!,
              orElse: () => d.members.first.name);
          final bm = context.bm;
          return Column(
            children: <Widget>[
              BmPageHeader(
                  title: 'Split expense', subtitle: d.group, showBack: true),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    BmCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(d.title, style: context.bmText.body),
                          const SizedBox(height: 4),
                          Text(formatInr(d.amount),
                              style: TextStyle(
                                  color: bm.textPrimary,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900)),
                          Text('Paid by ${d.paidBy}',
                              style: context.bmText.caption),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    BmSegmented(
                      items: const <String>['Equally', 'By amount', 'By %'],
                      selected: _mode,
                      onChanged: (i) {
                        if (i == 0) {
                          setState(() => _mode = 0);
                        } else {
                          showComingSoon(context, 'Uneven splits');
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    BmCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        children: <Widget>[
                          for (final m in d.members)
                            _MemberRow(
                              member: m,
                              on: included[m.name]!,
                              share: included[m.name]!
                                  ? formatInr(
                                      share + (m.name == payer ? remainder : 0))
                                  : '—',
                              onChanged: (v) =>
                                  setState(() => included[m.name] = v),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (count == 0)
                      Text('Select at least one person to split with',
                          style: TextStyle(
                              color: bm.amberText, fontWeight: FontWeight.w700))
                    else
                      Text(
                        '$count of ${d.members.length} people · '
                        '${formatInr(share)} each'
                        '${remainder != 0 ? ' (+${formatInr(remainder)} to $payer)' : ''}'
                        ' · balanced',
                        style: TextStyle(
                            color: bm.successText, fontWeight: FontWeight.w700),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: BmButton(
                  label: 'Save split',
                  onPressed:
                      count == 0 ? null : comingSoon(context, 'Saving splits'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.member,
    required this.on,
    required this.share,
    required this.onChanged,
  });

  final SplitMember member;
  final bool on;
  final String share;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return Semantics(
      checked: on,
      label: '${member.name}, share $share',
      excludeSemantics: true,
      onTap: () => onChanged(!on),
      child: InkWell(
        onTap: () => onChanged(!on),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: <Widget>[
              BmInitialAvatar(
                  text: member.initial,
                  tone: on ? BmTone.accent : BmTone.blue,
                  size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Text(member.name,
                    style: TextStyle(
                        color: on ? bm.textPrimary : bm.textTertiary,
                        fontWeight: FontWeight.w700)),
              ),
              Text(share,
                  style: TextStyle(
                      color: on ? bm.textPrimary : bm.textTertiary,
                      fontWeight: FontWeight.w800)),
              Checkbox(
                value: on,
                onChanged: (v) => onChanged(v ?? false),
                activeColor: bm.brand,
                checkColor: bm.onBrand,
                side: BorderSide(color: bm.borderStrong, width: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
