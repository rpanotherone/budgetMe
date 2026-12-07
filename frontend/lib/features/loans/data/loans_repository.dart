import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A loan as the Loans screen shows it. No loans backend exists yet; [MockLoansRepository] serves [mockLoans],
/// which is also the single source for loan EMIs on the Recurring screen (R3-2).
class Loan {
  const Loan({
    required this.name,
    required this.detail,
    required this.outstanding,
    required this.icon,
    required this.tone,
    this.emi = 0,
    this.dueInDays,
    this.note,
    this.lent = false,
    this.progress,
    this.progressLabel,
  });

  final String name;
  final String detail;

  /// Amount still owed (rupees).
  final double outstanding;
  final IconData icon;
  final BmTone tone;

  /// Monthly EMI (rupees); 0 when the loan has no EMI.
  final double emi;

  /// Days until the next EMI; null when there is no scheduled EMI.
  final int? dueInDays;

  /// Status shown instead of the EMI for loans without one (e.g. "Overdue").
  final String? note;

  /// Money owed TO the user (not counted in "I owe").
  final bool lent;

  /// Share repaid (0..1) for the per-loan progress bar; null when not applicable.
  final double? progress;
  final String? progressLabel;

  String get amount => formatInr(outstanding);
  String get meta => emi > 0 ? '${formatInr(emi)}/mo' : (note ?? '');
}

/// Monthly income used for the "% of income" line (same figure as the budget mock).
const double mockMonthlyIncome = 68000;

/// The one mock loan list (Loans and Recurring both read it).
const List<Loan> mockLoans = <Loan>[
  Loan(
      name: 'HDFC home loan',
      detail: '8.5% | 202 EMIs left',
      outstanding: 1610000,
      emi: 15000,
      dueInDays: 1,
      icon: Icons.account_balance_rounded,
      tone: BmTone.danger,
      progress: 38 / 240,
      progressLabel: 'Paid 38 of 240 EMIs'),
  Loan(
      name: 'Car loan · SBI',
      detail: '9.1% | 38 EMIs left',
      outstanding: 232000,
      emi: 7400,
      dueInDays: 9,
      icon: Icons.directions_car_rounded,
      tone: BmTone.amber,
      progress: 22 / 60,
      progressLabel: 'Paid 22 of 60 EMIs'),
  Loan(
      name: 'Ramesh friend',
      detail: '0% | Due soon',
      outstanding: 25000,
      note: 'Due soon',
      icon: Icons.person_rounded,
      tone: BmTone.amber),
  Loan(
      name: 'SBI Credit Card',
      detail: '36% | Revolving',
      outstanding: 12500,
      note: 'Overdue',
      icon: Icons.credit_card_rounded,
      tone: BmTone.danger),
  Loan(
      name: 'Priya (lent)',
      detail: 'Lent in October',
      outstanding: 18000,
      lent: true,
      icon: Icons.person_outline_rounded,
      tone: BmTone.success),
];

/// Totals computed from the loans (never hard-coded; R3-1).
class LoansOutstanding {
  const LoansOutstanding({
    required this.total,
    required this.owedToMe,
    required this.emisThisMonth,
    required this.incomeSharePercent,
  });

  factory LoansOutstanding.from(List<Loan> loans,
      {double income = mockMonthlyIncome}) {
    final owe = loans.where((l) => !l.lent);
    final total = owe.fold<double>(0, (s, l) => s + l.outstanding);
    final emis = owe.fold<double>(0, (s, l) => s + l.emi);
    return LoansOutstanding(
      total: total,
      owedToMe: loans
          .where((l) => l.lent)
          .fold<double>(0, (s, l) => s + l.outstanding),
      emisThisMonth: emis,
      incomeSharePercent: income <= 0 ? 0 : (emis / income * 100).round(),
    );
  }

  final double total;
  final double owedToMe;
  final double emisThisMonth;
  final int incomeSharePercent;
}

abstract class LoansRepository {
  Future<List<Loan>> activeLoans();
}

class MockLoansRepository implements LoansRepository {
  const MockLoansRepository();

  @override
  Future<List<Loan>> activeLoans() async => mockLoans;
}

final Provider<LoansRepository> loansRepositoryProvider =
    Provider<LoansRepository>((ref) => const MockLoansRepository());

final FutureProvider<List<Loan>> activeLoansProvider =
    FutureProvider<List<Loan>>(
        (ref) => ref.watch(loansRepositoryProvider).activeLoans());

final FutureProvider<LoansOutstanding> loansOutstandingProvider =
    FutureProvider<LoansOutstanding>((ref) async =>
        LoansOutstanding.from(await ref.watch(activeLoansProvider.future)));
