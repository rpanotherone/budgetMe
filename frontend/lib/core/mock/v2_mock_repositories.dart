import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/features/investments/data/investments_repository.dart';
import 'package:spenticals/features/loans/data/loans_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Repository interfaces + mock implementations for the v2 screens whose backend modules do not exist yet
/// (recurring bills, receipts, rules, insights, group splits). No endpoints are assumed: swap the provider override
/// for a real implementation when the module ships. Data mirrors design/v2 mockups.

// ---------------------------------------------------------------- Recurring

class RecurringBill {
  const RecurringBill({
    required this.name,
    required this.frequency,
    required this.amount,
    required this.dueInDays,
    required this.status,
    required this.tone,
    this.estimate = false,
  });

  final String name;
  final String frequency;
  final double amount;
  final int dueInDays;
  final String status;
  final BmTone tone;
  final bool estimate;
}

abstract class RecurringRepository {
  Future<List<RecurringBill>> upcoming();
}

class MockRecurringRepository implements RecurringRepository {
  const MockRecurringRepository();

  @override
  Future<List<RecurringBill>> upcoming() async {
    // R3-2: loan EMIs come from the shared mock loan list, so Loans and Recurring agree.
    final emis = <RecurringBill>[
      for (final l in mockLoans)
        if (!l.lent && l.emi > 0 && l.dueInDays != null)
          RecurringBill(
              name: '${l.name} EMI',
              frequency: 'Monthly · auto-debit',
              amount: l.emi,
              dueInDays: l.dueInDays!,
              status: l.dueInDays == 1 ? 'Tomorrow' : 'Scheduled',
              tone: l.dueInDays! <= 3 ? BmTone.amber : BmTone.success),
    ];
    return <RecurringBill>[..._otherBills, ...emis]
      ..sort((a, b) => a.dueInDays.compareTo(b.dueInDays));
  }

  static const List<RecurringBill> _otherBills = <RecurringBill>[
        RecurringBill(
            name: 'Netflix',
            frequency: 'Monthly · card',
            amount: 649,
            dueInDays: 4,
            status: 'In 4 days',
            tone: BmTone.accent),
        RecurringBill(
            name: 'BESCOM Bill',
            frequency: 'Monthly · varies',
            amount: 1850,
            dueInDays: 5,
            status: 'Estimate',
            tone: BmTone.blue,
            estimate: true),
        RecurringBill(
            name: 'SIP — Index fund',
            frequency: 'Monthly',
            amount: mockMutualFundSip,
            dueInDays: 5,
            status: 'Scheduled',
            tone: BmTone.success),
      ];
}

final Provider<RecurringRepository> recurringRepositoryProvider =
    Provider<RecurringRepository>((ref) => const MockRecurringRepository());

final FutureProvider<List<RecurringBill>> recurringBillsProvider =
    FutureProvider<List<RecurringBill>>(
        (ref) => ref.watch(recurringRepositoryProvider).upcoming());

// ---------------------------------------------------------------- Rules

class BudgetRule {
  const BudgetRule({
    required this.name,
    required this.condition,
    required this.action,
    required this.stat,
    required this.enabled,
  });

  final String name;
  final String condition;
  final String action;
  final String stat;
  final bool enabled;
}

abstract class RulesRepository {
  Future<List<BudgetRule>> rules();
}

class MockRulesRepository implements RulesRepository {
  const MockRulesRepository();

  @override
  Future<List<BudgetRule>> rules() async => const <BudgetRule>[
        BudgetRule(
            name: 'Swiggy and Zomato → Takeaway',
            condition: 'merchant contains "Swiggy" or "Zomato"',
            action: 'category = Takeaway',
            stat: 'Matched 14 times this month',
            enabled: true),
        BudgetRule(
            name: 'Large spend alert',
            condition: 'amount > ₹5,000',
            action: 'notify me',
            stat: 'Last fired 3 Nov',
            enabled: true),
        BudgetRule(
            name: 'Salary auto-tag',
            condition: 'credit from "ACME PAYROLL"',
            action: 'category = Salary, plan income',
            stat: 'Matched 1 time',
            enabled: true),
        BudgetRule(
            name: 'Weekend cap',
            condition: 'Food on Sat or Sun > ₹1,500',
            action: 'warn before saving',
            stat: 'Paused',
            enabled: false),
      ];
}

final Provider<RulesRepository> rulesRepositoryProvider =
    Provider<RulesRepository>((ref) => const MockRulesRepository());

final FutureProvider<List<BudgetRule>> rulesProvider =
    FutureProvider<List<BudgetRule>>(
        (ref) => ref.watch(rulesRepositoryProvider).rules());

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

// ---------------------------------------------------------------- Group split

class SplitMember {
  const SplitMember(this.initial, this.name, {this.included = true});

  final String initial;
  final String name;
  final bool included;
}

class SplitDraft {
  const SplitDraft({
    required this.group,
    required this.title,
    required this.amount,
    required this.paidBy,
    required this.members,
  });

  final String group;
  final String title;
  final double amount;
  final String paidBy;
  final List<SplitMember> members;
}

abstract class GroupSplitRepository {
  Future<SplitDraft> draft();
}

class MockGroupSplitRepository implements GroupSplitRepository {
  const MockGroupSplitRepository();

  @override
  Future<SplitDraft> draft() async => const SplitDraft(
        group: 'Goa trip',
        title: "Dinner at Fisherman's Wharf",
        amount: 3600,
        paidBy: 'you',
        members: <SplitMember>[
          SplitMember('A', 'You'),
          SplitMember('R', 'Riya'),
          SplitMember('S', 'Sahil'),
          SplitMember('V', 'Vikram'),
          SplitMember('M', 'Meera', included: false),
        ],
      );
}

final Provider<GroupSplitRepository> groupSplitRepositoryProvider =
    Provider<GroupSplitRepository>((ref) => const MockGroupSplitRepository());

final FutureProvider<SplitDraft> splitDraftProvider =
    FutureProvider<SplitDraft>(
        (ref) => ref.watch(groupSplitRepositoryProvider).draft());
