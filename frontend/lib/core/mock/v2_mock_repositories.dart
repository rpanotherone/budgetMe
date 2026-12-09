import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Repository interfaces + mock implementations for the v2 screens whose backend modules do not exist yet
/// (receipts, insights). No endpoints are assumed: swap the provider override
/// for a real implementation when the module ships. Data mirrors design/v2 mockups.

// ---------------------------------------------------------------- Insights

class InsightCard {
  const InsightCard({
    required this.glyph,
    required this.title,
    required this.body,
    required this.cta,
    required this.tone,
  });

  final String glyph;
  final String title;
  final String body;
  final String cta;
  final BmTone tone;
}

class InsightsSummary {
  const InsightsSummary({required this.headline, required this.cards});

  final String headline;
  final List<InsightCard> cards;
}

abstract class InsightsRepository {
  Future<InsightsSummary> thisMonth();
}

class MockInsightsRepository implements InsightsRepository {
  const MockInsightsRepository();

  @override
  Future<InsightsSummary> thisMonth() async => const InsightsSummary(
        headline: 'You are on track to save ₹11,000, but food is running hot.',
        cards: <InsightCard>[
          InsightCard(
              glyph: '!',
              title: 'Food will cross its envelope',
              body:
                  'At this pace you will spend ₹5,600, ₹600 over plan. Most of it is weekend takeaway.',
              cta: 'Set a weekend cap',
              tone: BmTone.amber),
          InsightCard(
              glyph: '↓',
              title: 'Transport is down 30%',
              body:
                  'Metro rides replaced cabs since 8 Nov. Move ₹1,200 to Savings?',
              cta: 'Move to Savings',
              tone: BmTone.success),
          InsightCard(
              glyph: '?',
              title: '2 subscriptions look unused',
              body:
                  'No activity on Hotstar and Audible for 60 days. ₹548 a month.',
              cta: 'Review',
              tone: BmTone.accent),
        ],
      );
}

final Provider<InsightsRepository> insightsRepositoryProvider =
    Provider<InsightsRepository>((ref) => const MockInsightsRepository());

final FutureProvider<InsightsSummary> insightsProvider =
    FutureProvider<InsightsSummary>(
        (ref) => ref.watch(insightsRepositoryProvider).thisMonth());

// ---------------------------------------------------------------- Receipts

class ReceiptField {
  const ReceiptField(this.label, this.value);

  final String label;
  final String value;
}

abstract class ReceiptRepository {
  /// Reads a captured receipt. The mock always returns the design's sample.
  Future<List<ReceiptField>> scan();
}

class MockReceiptRepository implements ReceiptRepository {
  const MockReceiptRepository();

  @override
  Future<List<ReceiptField>> scan() async => const <ReceiptField>[
        ReceiptField('Merchant', 'Big Basket'),
        ReceiptField('Amount', '₹1,240'),
        ReceiptField('Date', '26 Nov'),
        ReceiptField('Category', 'Groceries'),
      ];
}

final Provider<ReceiptRepository> receiptRepositoryProvider =
    Provider<ReceiptRepository>((ref) => const MockReceiptRepository());

final FutureProvider<List<ReceiptField>> receiptScanProvider =
    FutureProvider<List<ReceiptField>>(
        (ref) => ref.watch(receiptRepositoryProvider).scan());
