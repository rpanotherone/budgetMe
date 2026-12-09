import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/features/loans/data/loan_models.dart';
import 'package:spenticals/features/loans/data/loans_repository.dart';

class FakeLoansRepository implements LoansRepository {
  @override
  Future<List<Loan>> list(String groupId) async => <Loan>[
        Loan(
          id: 'l1',
          direction: LoanDirection.borrowed,
          name: 'A rather long bank name for a home loan',
          principalPaise: 160000000,
          emiPaise: 1500000,
          interestRate: 8.5,
          startDate: DateTime(2024, 1, 1),
          dueDate: DateTime(2026, 1, 1),
          payments: <LoanPayment>[LoanPayment(id: 'p', amountPaise: 1500000, paidOn: DateTime(2026, 11, 1))],
        ),
        Loan(
            id: 'l2',
            direction: LoanDirection.lent,
            name: 'Priya',
            principalPaise: 1800000,
            startDate: DateTime(2026, 10, 1)),
      ];

  @override
  Future<void> create(String groupId, LoanDraft draft) async {}
  @override
  Future<void> delete(String groupId, String loanId) async {}
  @override
  Future<void> addPayment(String groupId, String loanId,
      {required int amountPaise, required DateTime paidOn, String? note}) async {}
  @override
  Future<void> deletePayment(String groupId, String loanId, String paymentId) async {}
}

List<Override> loansOverrides() => <Override>[loansRepositoryProvider.overrideWithValue(FakeLoansRepository())];
