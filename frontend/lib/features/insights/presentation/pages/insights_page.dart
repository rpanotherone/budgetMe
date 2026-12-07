import 'package:spenticals/core/mock/v2_mock_repositories.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/core/widgets/v2/bm_rows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// AI insights (design/v2/Insights): one-line monthly summary, insight cards with a call to action, ask box.
class InsightsPage extends ConsumerWidget {
  const InsightsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insights = ref.watch(insightsProvider);
    final bm = context.bm;
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(
              title: 'Insights', subtitle: 'Updated today', showBack: true),
          Expanded(
            child: AsyncValueView<InsightsSummary>(
              value: insights,
              onRetry: () => ref.invalidate(insightsProvider),
              data: (s) => ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: bm.brandContainer,
                      border: Border.all(color: bm.brandContainerBorder),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('THIS MONTH IN ONE LINE',
                            style: TextStyle(
                                color: bm.accentText,
                                fontSize: 11,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Text(s.headline,
                            style: TextStyle(
                                color: bm.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final c in s.cards)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: BmCard(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            BmInitialAvatar(
                                text: c.glyph, tone: c.tone, size: 36),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(c.title,
                                      style: TextStyle(
                                          color: bm.textPrimary,
                                          fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 4),
                                  Text(c.body, style: context.bmText.body),
                                  TextButton(
                                    onPressed: comingSoon(context, c.cta),
                                    style: TextButton.styleFrom(
                                      foregroundColor: bm.glyph(c.tone),
                                      padding: EdgeInsets.zero,
                                      minimumSize: const Size(44, 44),
                                    ),
                                    child: Text(c.cta,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Semantics(
                    button: true,
                    label: 'Ask about your money',
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: comingSoon(context, 'Ask about your money'),
                      child: Container(
                        height: 52,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: bm.field,
                          border: Border.all(color: bm.borderStrong),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text('Ask about your money',
                                  style: TextStyle(color: bm.textTertiary)),
                            ),
                            Icon(Icons.arrow_upward_rounded, color: bm.brand),
                          ],
                        ),
                      ),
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
