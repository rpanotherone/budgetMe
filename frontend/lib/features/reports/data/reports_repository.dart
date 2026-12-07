import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// v2 Reports data (design/v2/Reports). No reports backend exists yet; [MockReportsRepository] serves design data.
class MonthSpend {
  const MonthSpend(this.month, this.amount);

  final String month;
  final double amount;
}

class CategoryShare {
  const CategoryShare(this.name, this.amount, this.tone);

  final String name;
  final double amount;
  final BmTone tone;
}

class ReportsSummary {
  const ReportsSummary({
    required this.months,
    required this.changePercent,
    required this.categories,
    required this.tip,
    required this.monthSpent,
  });

  /// Total spent this month (the base for category shares).
  final double monthSpent;

  /// Last six months, oldest first; the last entry is the current month.
  final List<MonthSpend> months;

  /// Change vs the previous six months (negative = less).
  final int changePercent;
  final List<CategoryShare> categories;
  final String tip;

  double get sixMonthTotal => months.fold<double>(0, (s, m) => s + m.amount);
}

abstract class ReportsRepository {
  Future<ReportsSummary> summary();
}

class MockReportsRepository implements ReportsRepository {
  const MockReportsRepository();

  @override
  Future<ReportsSummary> summary() async => const ReportsSummary(
        months: <MonthSpend>[
          MonthSpend('Jun', 30200),
          MonthSpend('Jul', 36900),
          MonthSpend('Aug', 26800),
          MonthSpend('Sep', 33500),
          MonthSpend('Oct', 39800),
          MonthSpend('Nov', 17000),
        ],
        changePercent: -8,
        monthSpent: 32550,
        categories: <CategoryShare>[
          CategoryShare('Rent', 15000, BmTone.accent),
          CategoryShare('Groceries', 8600, BmTone.amber),
          CategoryShare('Food', 4600, BmTone.danger),
          CategoryShare('Transport', 2100, BmTone.blue),
        ],
        tip:
            'Tip: Transport fell 30% since you started taking the metro. That is ₹1,200 more in savings each month.',
      );
}

final Provider<ReportsRepository> reportsRepositoryProvider =
    Provider<ReportsRepository>((ref) => const MockReportsRepository());

final FutureProvider<ReportsSummary> reportsSummaryProvider =
    FutureProvider<ReportsSummary>(
        (ref) => ref.watch(reportsRepositoryProvider).summary());
