import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/features/loans/data/loan_models.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart' show isoDate, parseIsoDate;

abstract class LoansRepository {
  Future<List<Loan>> list(String groupId);
  Future<void> create(String groupId, LoanDraft draft);
  Future<void> delete(String groupId, String loanId);
  Future<void> addPayment(String groupId, String loanId,
      {required int amountPaise, required DateTime paidOn, String? note});
  Future<void> deletePayment(String groupId, String loanId, String paymentId);
}

int _paise(Object? wire) => ((wire as num) * 100).round();

Loan loanFromJson(Map<String, dynamic> j) => Loan(
      id: j['id'] as String,
      direction: LoanDirection.parse(j['direction'] as String),
      name: j['name'] as String,
      principalPaise: _paise(j['principal']),
      interestRate: (j['interestRate'] as num?)?.toDouble(),
      emiPaise: j['emi'] == null ? null : _paise(j['emi']),
      startDate: parseIsoDate(j['startDate']),
      dueDate: j['dueDate'] == null ? null : parseIsoDate(j['dueDate']),
      note: j['note'] as String?,
      payments: <LoanPayment>[
        for (final p in j['payments'] as List<dynamic>? ?? const <dynamic>[])
          LoanPayment(
              id: (p as Map<String, dynamic>)['id'] as String,
              amountPaise: _paise(p['amount']),
              paidOn: parseIsoDate(p['paidOn']),
              note: p['note'] as String?),
      ],
    );

class HttpLoansRepository implements LoansRepository {
  const HttpLoansRepository(this._dio);

  final Dio _dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapTransactionError(e);
    }
  }

  @override
  Future<List<Loan>> list(String groupId) => _run(() async {
        final r = await _dio.get<Object?>(ApiEndpoints.groupLoans(groupId));
        final data = (r.data! as Map<String, dynamic>)['data'] as List<dynamic>;
        return [for (final j in data) loanFromJson(j as Map<String, dynamic>)];
      });

  @override
  Future<void> create(String groupId, LoanDraft d) => _run(() async {
        await _dio.post<Object?>(ApiEndpoints.groupLoans(groupId), data: <String, dynamic>{
          'direction': d.direction.wire,
          'name': d.name.trim(),
          'principal': paiseToWire(d.principalPaise),
          if (d.interestRate != null) 'interestRate': d.interestRate,
          if (d.emiPaise != null) 'emi': paiseToWire(d.emiPaise!),
          'startDate': isoDate(d.startDate),
          if (d.dueDate != null) 'dueDate': isoDate(d.dueDate!),
          if (d.note != null && d.note!.trim().isNotEmpty) 'note': d.note!.trim(),
        });
      });

  @override
  Future<void> delete(String groupId, String loanId) => _run(() async {
        await _dio.delete<Object?>(ApiEndpoints.groupLoan(groupId, loanId));
      });

  @override
  Future<void> addPayment(String groupId, String loanId,
          {required int amountPaise, required DateTime paidOn, String? note}) =>
      _run(() async {
        await _dio.post<Object?>(ApiEndpoints.groupLoanPayments(groupId, loanId), data: <String, dynamic>{
          'amount': paiseToWire(amountPaise),
          'paidOn': isoDate(paidOn),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        });
      });

  @override
  Future<void> deletePayment(String groupId, String loanId, String paymentId) => _run(() async {
        await _dio.delete<Object?>('${ApiEndpoints.groupLoanPayments(groupId, loanId)}/$paymentId');
      });
}

final Provider<LoansRepository> loansRepositoryProvider = Provider<LoansRepository>(
  (Ref ref) => ref.watch(dataSourceProvider) == DataSource.local
      ? ref.watch(localLoansRepositoryProvider)
      : HttpLoansRepository(ref.watch(dioProvider)),
);
