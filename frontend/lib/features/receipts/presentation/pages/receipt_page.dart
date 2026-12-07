import 'package:spenticals/core/mock/v2_mock_repositories.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/core/widgets/v2/bm_rows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Receipt (design/v2/Receipt): captured image preview, fields read automatically, Retake / Use details.
class ReceiptPage extends ConsumerWidget {
  const ReceiptPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scan = ref.watch(receiptScanProvider);
    final bm = context.bm;
    return BmPage(
      body: Column(
        children: <Widget>[
          BmPageHeader(
            title: 'Receipt',
            showBack: true,
            actions: <Widget>[
              TextButton(
                onPressed: comingSoon(context, 'Remove receipt'),
                style: TextButton.styleFrom(
                    foregroundColor: bm.dangerText,
                    minimumSize: const Size(44, 44)),
                child: const Text('Remove'),
              ),
            ],
          ),
          Expanded(
            child: AsyncValueView<List<ReceiptField>>(
              value: scan,
              onRetry: () => ref.invalidate(receiptScanProvider),
              data: (fields) => ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  Semantics(
                    label: 'Receipt image preview',
                    image: true,
                    child: Container(
                      height: 220,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bm.field,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: bm.border),
                      ),
                      child: Icon(Icons.receipt_long_rounded,
                          size: 64, color: bm.textTertiary),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: BmPill(
                        label: 'Read automatically',
                        color: bm.success,
                        icon: Icons.auto_awesome_rounded),
                  ),
                  const BmSectionLabel('We found · check before saving'),
                  BmCard(
                    child: Column(
                      children: <Widget>[
                        for (final f in fields)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                    child: Text(f.label,
                                        style: context.bmText.caption)),
                                Text(f.value,
                                    style: TextStyle(
                                        color: bm.textPrimary,
                                        fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: BmButton(
                          label: 'Retake',
                          variant: BmButtonVariant.secondary,
                          onPressed: comingSoon(context, 'Camera capture'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: BmButton(
                          label: 'Use details',
                          onPressed: () {
                            // Deep-linked / reloaded: nothing to pop, fall back to Home.
                            if (GoRouter.of(context).canPop()) {
                              context.pop();
                            } else {
                              context.go('/home');
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text('JPG, PNG or PDF up to 5 MB',
                        style: context.bmText.caption),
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
