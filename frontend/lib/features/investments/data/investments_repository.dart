import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// v2 investments data (design/v2/Investments). No investments backend exists yet; the mock serves design data.
class Holding {
  const Holding({
    required this.name,
    required this.meta,
    required this.value,
    required this.gainPercent,
    required this.icon,
    required this.tone,
  });

  final String name;
  final String meta;
  final double value;

  /// Positive = gain, negative = loss.
  final double gainPercent;
  final IconData icon;
  final BmTone tone;
}

class Portfolio {
  const Portfolio({
    required this.holdings,
    required this.invested,
    required this.sipsThisMonth,
  });

  final List<Holding> holdings;
  final double invested;
  final double sipsThisMonth;

  double get currentValue => holdings.fold<double>(0, (s, h) => s + h.value);
  double get gain => currentValue - invested;
  double get gainPercent => invested <= 0 ? 0 : gain / invested * 100;
}

abstract class InvestmentsRepository {
  Future<Portfolio> portfolio();
}

class MockInvestmentsRepository implements InvestmentsRepository {
  const MockInvestmentsRepository();

  @override
  Future<Portfolio> portfolio() async => const Portfolio(
        invested: 110500,
        sipsThisMonth: 8000,
        holdings: <Holding>[
          Holding(
              name: 'Mutual funds',
              meta: '3 SIPs · ₹6,000 / month',
              value: 59900,
              gainPercent: 15.2,
              icon: Icons.pie_chart_rounded,
              tone: BmTone.accent),
          Holding(
              name: 'PPF',
              meta: 'Matures in 13 years',
              value: 32400,
              gainPercent: 7.1,
              icon: Icons.savings_rounded,
              tone: BmTone.success),
          Holding(
              name: 'Stocks',
              meta: '5 holdings',
              value: 20000,
              gainPercent: -2.4,
              icon: Icons.show_chart_rounded,
              tone: BmTone.amber),
          Holding(
              name: 'Fixed deposit',
              meta: 'SBI · 7.0% · 12 months',
              value: 12500,
              gainPercent: 4.2,
              icon: Icons.account_balance_rounded,
              tone: BmTone.blue),
        ],
      );
}

final Provider<InvestmentsRepository> investmentsRepositoryProvider =
    Provider<InvestmentsRepository>((ref) => const MockInvestmentsRepository());

final FutureProvider<Portfolio> portfolioProvider = FutureProvider<Portfolio>(
    (ref) => ref.watch(investmentsRepositoryProvider).portfolio());
