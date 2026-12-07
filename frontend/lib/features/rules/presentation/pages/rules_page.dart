import 'package:spenticals/core/mock/v2_mock_repositories.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/core/widgets/v2/bm_choice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Rules (design/v2/Rules): IF / THEN cards with an on/off switch. Toggles are local until the module ships.
class RulesPage extends ConsumerStatefulWidget {
  const RulesPage({super.key});

  @override
  ConsumerState<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends ConsumerState<RulesPage> {
  final Map<int, bool> _overrides = <int, bool>{};

  @override
  Widget build(BuildContext context) {
    final rules = ref.watch(rulesProvider);
    return BmPage(
      body: Column(
        children: <Widget>[
          BmPageHeader(
            title: 'Rules',
            showBack: true,
            actions: <Widget>[
              BmIconAction(
                icon: Icons.add_rounded,
                tooltip: 'New rule',
                onPressed: comingSoon(context, 'New rule'),
              ),
            ],
          ),
          Expanded(
            child: AsyncValueView<List<BudgetRule>>(
              value: rules,
              onRetry: () => ref.invalidate(rulesProvider),
              data: (list) => ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  Text(
                    'Rules run on every new transaction. They sort, tag and alert for you.',
                    style: context.bmText.body,
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < list.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _RuleCard(
                        rule: list[i],
                        enabled: _overrides[i] ?? list[i].enabled,
                        onChanged: (v) => setState(() => _overrides[i] = v),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({
    required this.rule,
    required this.enabled,
    required this.onChanged,
  });

  final BudgetRule rule;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    TextSpan kw(String t) => TextSpan(
        text: '$t ',
        style: TextStyle(color: bm.accentText, fontWeight: FontWeight.w800));
    return BmCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(rule.name,
                    style: TextStyle(
                        color: bm.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 15)),
                const SizedBox(height: 6),
                Text.rich(
                  TextSpan(
                    style: TextStyle(color: bm.textSecondary, fontSize: 13),
                    children: <InlineSpan>[
                      kw('IF'),
                      TextSpan(text: '${rule.condition}  '),
                      kw('THEN'),
                      TextSpan(text: rule.action),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(rule.stat, style: context.bmText.caption),
              ],
            ),
          ),
          BmSwitch(
            value: enabled,
            onChanged: onChanged,
            label: '${rule.name} ${enabled ? 'on' : 'off'}',
          ),
        ],
      ),
    );
  }
}
