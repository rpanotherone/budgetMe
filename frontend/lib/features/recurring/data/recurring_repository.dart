import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart' show isoDate;
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/recurring/data/recurrence.dart';
import 'package:spenticals/features/recurring/data/recurring_models.dart';

abstract class RecurringRepository {
  Future<List<RecurringRule>> list(String groupId);

  Future<RecurringRule> create(
    String groupId, {
    required CategoryType type,
    required int amountPaise,
    required String categoryId,
    required Frequency frequency,
    required DateTime startDate,
    DateTime? endDate,
    String? description,
  });

  /// Stops the rule. Entries it already created stay.
  Future<void> delete(String groupId, String id);

  /// Adds every entry that came due up to today, once each. Safe to call as often as you like.
  Future<RecurringRun> processDue(String groupId);
}

class HttpRecurringRepository implements RecurringRepository {
  const HttpRecurringRepository(this._dio);

  final Dio _dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapTransactionError(e);
    }
  }

  @override
  Future<List<RecurringRule>> list(String groupId) => _run(() async {
        final r = await _dio.get<Object?>(ApiEndpoints.groupRecurring(groupId));
        final data = (r.data! as Map<String, dynamic>)['data'] as List<dynamic>;
        return [for (final j in data) RecurringRule.fromJson(j as Map<String, dynamic>)];
      });

  @override
  Future<RecurringRule> create(
    String groupId, {
    required CategoryType type,
    required int amountPaise,
    required String categoryId,
    required Frequency frequency,
    required DateTime startDate,
    DateTime? endDate,
    String? description,
  }) =>
      _run(() async {
        final r = await _dio.post<Object?>(ApiEndpoints.groupRecurring(groupId), data: <String, dynamic>{
          'type': type.apiValue,
          'amount': paiseToWire(amountPaise),
          'categoryId': categoryId,
          'frequency': frequency.wire,
          'startDate': isoDate(startDate),
          if (endDate != null) 'endDate': isoDate(endDate),
          if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
        });
        return parseData(r.data, RecurringRule.fromJson);
      });

  @override
  Future<void> delete(String groupId, String id) => _run(() async {
        await _dio.delete<Object?>(ApiEndpoints.groupRecurringItem(groupId, id));
      });

  @override
  Future<RecurringRun> processDue(String groupId) => _run(() async {
        final r = await _dio.post<Object?>(ApiEndpoints.groupRecurringProcess(groupId));
        final d = (r.data! as Map<String, dynamic>)['data'] as Map<String, dynamic>;
        return RecurringRun(created: (d['created'] as num).toInt(), skipped: (d['skipped'] as num).toInt());
      });
}

final Provider<RecurringRepository> recurringRepositoryProvider = Provider<RecurringRepository>(
  (Ref ref) => ref.watch(dataSourceProvider) == DataSource.local
      ? ref.watch(localRecurringRepositoryProvider)
      : HttpRecurringRepository(ref.watch(dioProvider)),
);
