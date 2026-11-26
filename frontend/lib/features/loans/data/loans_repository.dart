import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A loan as the Loans screen shows it. No loans backend exists yet; [MockLoansRepository] serves design data.
class Loan {
  const Loan({
    required this.name,
    required this.detail,
    required this.amount,
    required this.meta,
    required this.icon,
    required this.tone,
    this.progress,
    this.progressLabel,
  });

  final String name;
  final String detail;
  final String amount;
  final String meta;
  final IconData icon;
  final BmTone tone;

  /// Share repaid (0..1) for the v2 per-loan progress bar; null when not applicable.
  final double? progress;

  /// e.g. "Paid 38 of 240".
  final String? progressLabel;
}

/// v2 total-outstanding card (design/v2/Loans).
class LoansOutstanding {
  const LoansOutstanding({
    required this.total,
    required this.emisThisMonth,
    required this.incomeSharePercent,
  });

  final double total;
  final double emisThisMonth;
  final int incomeSharePercent;
}

abstract class LoansRepository {
  Future<List<Loan>> activeLoans();

  Future<LoansOutstanding> outstanding();
}

class MockLoansRepository implements LoansRepository {
  const MockLoansRepository();

  @override
  Future<List<Loan>> activeLoans() async => const <Loan>[
        Loan(
            name: 'HDFC Home Loan',
            detail: '8.5% | 180 EMIs left',
            amount: '₹42L',
            meta: '₹22,500/mo',
            icon: Icons.account_balance_rounded,
            tone: BmTone.danger,
            progress: 0.30,
            progressLabel: 'Paid ₹18L of ₹60L'),
        Loan(
            name: 'Ramesh friend',
            detail: '0% | Due 30 Jun',
            amount: '₹25,000',
            meta: 'Due soon',
            icon: Icons.person_rounded,
            tone: BmTone.amber),
        Loan(
            name: 'SBI Credit Card',
            detail: '36% | Revolving',
            amount: '₹12,500',
            meta: 'Overdue',
            icon: Icons.credit_card_rounded,
            tone: BmTone.danger),
      ];

  @override
  Future<LoansOutstanding> outstanding() async => const LoansOutstanding(
      total: 222500, emisThisMonth: 35000, incomeSharePercent: 41);
}

final Provider<LoansRepository> loansRepositoryProvider =
    Provider<LoansRepository>((ref) => const MockLoansRepository());

final FutureProvider<LoansOutstanding> loansOutstandingProvider =
    FutureProvider<LoansOutstanding>(
        (ref) => ref.watch(loansRepositoryProvider).outstanding());

final FutureProvider<List<Loan>> activeLoansProvider =
    FutureProvider<List<Loan>>(
        (ref) => ref.watch(loansRepositoryProvider).activeLoans());
