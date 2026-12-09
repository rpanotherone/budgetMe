enum LoanDirection {
  borrowed,
  lent;

  String get wire => name.toUpperCase();

  static LoanDirection parse(String raw) => raw.toUpperCase() == 'LENT' ? lent : borrowed;
}

class LoanPayment {
  const LoanPayment({required this.id, required this.amountPaise, required this.paidOn, this.note});

  final String id;
  final int amountPaise;
  final DateTime paidOn;
  final String? note;
}

class Loan {
  const Loan({
    required this.id,
    required this.direction,
    required this.name,
    required this.principalPaise,
    required this.startDate,
    this.interestRate,
    this.emiPaise,
    this.dueDate,
    this.note,
    this.payments = const <LoanPayment>[],
  });

  final String id;
  final LoanDirection direction;
  final String name;
  final int principalPaise;
  final double? interestRate;
  final int? emiPaise;
  final DateTime startDate;
  final DateTime? dueDate;
  final String? note;
  final List<LoanPayment> payments;

  int get paidPaise => payments.fold<int>(0, (s, p) => s + p.amountPaise);

  /// Never below zero (an edited amount may be under what was already repaid).
  int get outstandingPaise => principalPaise > paidPaise ? principalPaise - paidPaise : 0;

  bool get settled => outstandingPaise == 0;

  /// Share repaid, 0..1.
  double get progress => principalPaise <= 0 ? 0 : (paidPaise / principalPaise).clamp(0, 1).toDouble();

  bool isOverdue(DateTime today) =>
      !settled && dueDate != null && dueDate!.isBefore(DateTime(today.year, today.month, today.day));
}

/// What the top of the Loans screen shows.
class LoanTotals {
  const LoanTotals({required this.iOwePaise, required this.owedToMePaise, required this.emiPaise});

  factory LoanTotals.of(List<Loan> loans) {
    var owe = 0;
    var owed = 0;
    var emi = 0;
    for (final l in loans) {
      if (l.direction == LoanDirection.borrowed) {
        owe += l.outstandingPaise;
        if (!l.settled) emi += l.emiPaise ?? 0;
      } else {
        owed += l.outstandingPaise;
      }
    }
    return LoanTotals(iOwePaise: owe, owedToMePaise: owed, emiPaise: emi);
  }

  final int iOwePaise;
  final int owedToMePaise;

  /// Monthly instalments of the loans still being repaid.
  final int emiPaise;
}

/// The details of a new loan.
class LoanDraft {
  const LoanDraft({
    required this.direction,
    required this.name,
    required this.principalPaise,
    required this.startDate,
    this.interestRate,
    this.emiPaise,
    this.dueDate,
    this.note,
  });

  final LoanDirection direction;
  final String name;
  final int principalPaise;
  final double? interestRate;
  final int? emiPaise;
  final DateTime startDate;
  final DateTime? dueDate;
  final String? note;
}
