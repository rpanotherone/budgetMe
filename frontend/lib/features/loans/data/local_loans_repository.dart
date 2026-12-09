import 'package:drift/drift.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/features/loans/data/loan_models.dart';
import 'package:spenticals/features/loans/data/loans_repository.dart';
import 'package:spenticals/features/recurring/data/recurrence.dart' show dayText, utcDay;
import 'package:spenticals/features/transactions/data/local_transactions_repository.dart' show maxTransactionPaise;
import 'package:spenticals/features/transactions/data/transaction_failure.dart';

/// Loans of one on-device profile (same rules as the server).
class LocalLoansRepository implements LoansRepository {
  LocalLoansRepository(this._db);

  final AppDatabase _db;

  Future<void> _group(String groupId) async {
    if (await _db.groupId() != groupId) throw const TransactionNotFoundFailure('Group not found');
  }

  DateTime _local(String s) {
    final d = utcDay(s);
    return DateTime(d.year, d.month, d.day);
  }

  void _amount(int paise) {
    if (paise <= 0 || paise > maxTransactionPaise) {
      throw const TransactionValidationFailure('Enter an amount more than 0');
    }
  }

  Future<Loan> _model(LoanRow r) async {
    final payments = await (_db.select(_db.loanPayments)
          ..where((p) => p.loanId.equals(r.id) & p.deletedAt.isNull())
          ..orderBy([(p) => OrderingTerm.asc(p.paidOn), (p) => OrderingTerm.asc(p.createdAt)]))
        .get();
    return Loan(
      id: r.id,
      direction: LoanDirection.parse(r.direction),
      name: r.name,
      principalPaise: r.principalPaise,
      interestRate: r.interestRate,
      emiPaise: r.emiPaise,
      startDate: _local(r.startDate),
      dueDate: r.dueDate == null ? null : _local(r.dueDate!),
      note: r.note,
      payments: <LoanPayment>[
        for (final p in payments)
          LoanPayment(id: p.id, amountPaise: p.amountPaise, paidOn: _local(p.paidOn), note: p.note),
      ],
    );
  }

  Future<LoanRow> _require(String groupId, String loanId) async {
    await _group(groupId);
    final r = await (_db.select(_db.loans)
          ..where((l) => l.id.equals(loanId) & l.groupId.equals(groupId) & l.deletedAt.isNull()))
        .getSingleOrNull();
    if (r == null) throw const TransactionNotFoundFailure('Loan not found');
    return r;
  }

  @override
  Future<List<Loan>> list(String groupId) async {
    await _group(groupId);
    final rows = await (_db.select(_db.loans)
          ..where((l) => l.groupId.equals(groupId) & l.deletedAt.isNull())
          ..orderBy([(l) => OrderingTerm.asc(l.startDate), (l) => OrderingTerm.asc(l.id)]))
        .get();
    return [for (final r in rows) await _model(r)];
  }

  @override
  Future<void> create(String groupId, LoanDraft d) async {
    await _group(groupId);
    final name = d.name.trim();
    if (name.isEmpty || name.runes.length > 100) {
      throw const TransactionValidationFailure('Enter a name of 1 to 100 characters');
    }
    _amount(d.principalPaise);
    if (d.emiPaise != null) _amount(d.emiPaise!);
    if (d.interestRate != null && (d.interestRate! < 0 || d.interestRate! > 100)) {
      throw const TransactionValidationFailure('Interest must be between 0 and 100');
    }
    if (d.dueDate != null && d.dueDate!.isBefore(d.startDate)) {
      throw const TransactionValidationFailure('The due date must not be before the start date');
    }
    await _db.transaction(() async {
      final id = _db.newId();
      final now = _db.nowMs();
      final note = d.note?.trim();
      await _db.into(_db.loans).insert(LoansCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            groupId: groupId,
            direction: d.direction.wire,
            name: name,
            principalPaise: d.principalPaise,
            interestRate: Value<double?>(d.interestRate),
            emiPaise: Value<int?>(d.emiPaise),
            startDate: dayText(d.startDate),
            dueDate: Value<String?>(d.dueDate == null ? null : dayText(d.dueDate!)),
            note: Value<String?>(note == null || note.isEmpty ? null : note),
          ));
      await _db.logChange('loan', id, 'insert');
    });
  }

  @override
  Future<void> delete(String groupId, String loanId) async {
    await _require(groupId, loanId);
    await _db.transaction(() async {
      final now = _db.nowMs();
      await (_db.update(_db.loans)..where((l) => l.id.equals(loanId))).write(LoansCompanion(
          deletedAt: Value<int?>(now), updatedAt: Value<int>(now), dirty: const Value<bool>(true)));
      await _db.logChange('loan', loanId, 'delete');
    });
  }

  @override
  Future<void> addPayment(String groupId, String loanId,
      {required int amountPaise, required DateTime paidOn, String? note}) async {
    final loan = await _model(await _require(groupId, loanId));
    _amount(amountPaise);
    if (amountPaise > loan.outstandingPaise) {
      throw const TransactionValidationFailure('A repayment cannot be more than what is still owed');
    }
    await _db.transaction(() async {
      final id = _db.newId();
      final now = _db.nowMs();
      final text = note?.trim();
      await _db.into(_db.loanPayments).insert(LoanPaymentsCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            loanId: loanId,
            amountPaise: amountPaise,
            paidOn: dayText(paidOn),
            note: Value<String?>(text == null || text.isEmpty ? null : text),
          ));
      await _db.logChange('loan_payment', id, 'insert');
    });
  }

  @override
  Future<void> deletePayment(String groupId, String loanId, String paymentId) async {
    await _require(groupId, loanId);
    await _db.transaction(() async {
      final now = _db.nowMs();
      final n = await (_db.update(_db.loanPayments)
            ..where((p) => p.id.equals(paymentId) & p.loanId.equals(loanId) & p.deletedAt.isNull()))
          .write(LoanPaymentsCompanion(
              deletedAt: Value<int?>(now), updatedAt: Value<int>(now), dirty: const Value<bool>(true)));
      if (n == 0) throw const TransactionNotFoundFailure('Repayment not found');
      await _db.logChange('loan_payment', paymentId, 'delete');
    });
  }
}
