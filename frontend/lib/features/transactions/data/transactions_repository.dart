import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/core/offline/offline_providers.dart';
import 'package:spenticals/core/offline/outbox.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/transactions/data/syncing_transactions_repository.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Page size of the Activity list (the API default; maximum 100).
const int transactionsPageSize = 20;

/// The Transactions API (docs/transactions/TRANSACTIONS_API.md), always inside one group. Money is integer paise on
/// this side. Every method throws a [TransactionFailure] on an API or network error.
abstract class TransactionsRepository {
  /// Any member. Newest date first; [filters] map to the query parameters.
  Future<TransactionPage> list(
    String groupId,
    TransactionFilters filters, {
    int page = 0,
    int size = transactionsPageSize,
  });

  /// ADMIN, EDITOR. The server links the active plan of the month of [date]; the client never sends a plan.
  Future<Transaction> create(
    String groupId, {
    required CategoryType type,
    required int amountPaise,
    required String categoryId,
    required DateTime date,
    String? description,
  });

  /// Any member.
  Future<Transaction> get(String groupId, String id);

  /// ADMIN any row, EDITOR own rows. [version] is the one the client read (409 when stale). Null fields stay
  /// unchanged; a blank [description] clears it. The type cannot change.
  Future<Transaction> update(
    String groupId,
    String id, {
    required int version,
    int? amountPaise,
    String? categoryId,
    DateTime? date,
    String? description,
  });

  /// Soft delete; ADMIN any row, EDITOR own rows. A second delete is 404.
  Future<void> delete(String groupId, String id);

  /// Any member. Both dates inclusive.
  Future<TransactionSummary> summary(
      String groupId, DateTime from, DateTime to);
}

/// Real implementation over the shared authenticated Dio client.
class HttpTransactionsRepository implements TransactionsRepository {
  const HttpTransactionsRepository(this._dio);

  final Dio _dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapTransactionError(e);
    }
  }

  @override
  Future<TransactionPage> list(
    String groupId,
    TransactionFilters filters, {
    int page = 0,
    int size = transactionsPageSize,
  }) =>
      _run(() async {
        final q = filters.query.trim();
        final r = await _dio.get<Object?>(
          ApiEndpoints.groupTransactions(groupId),
          queryParameters: <String, dynamic>{
            if (filters.type != null) 'type': filters.type!.apiValue,
            if (filters.categoryId != null) 'categoryId': filters.categoryId,
            if (filters.from != null) 'from': isoDate(filters.from!),
            if (filters.to != null) 'to': isoDate(filters.to!),
            if (q.isNotEmpty) 'q': q,
            'page': page,
            'size': size,
          },
        );
        return parseData(r.data, TransactionPage.fromJson);
      });

  @override
  Future<Transaction> create(
    String groupId, {
    required CategoryType type,
    required int amountPaise,
    required String categoryId,
    required DateTime date,
    String? description,
    String? idempotencyKey,
  }) =>
      _run(() async {
        final r = await _dio.post<Object?>(
          ApiEndpoints.groupTransactions(groupId),
          // Sending the same key again returns the entry already created.
          options: idempotencyKey == null
              ? null
              : Options(headers: <String, dynamic>{'Idempotency-Key': idempotencyKey}),
          data: <String, dynamic>{
            'type': type.apiValue,
            'amount': paiseToWire(amountPaise),
            'categoryId': categoryId,
            'txnDate': isoDate(date),
            if (description != null && description.trim().isNotEmpty)
              'description': description.trim(),
          },
        );
        return parseData(r.data, Transaction.fromJson);
      });

  @override
  Future<Transaction> get(String groupId, String id) => _run(() async {
        final r =
            await _dio.get<Object?>(ApiEndpoints.groupTransaction(groupId, id));
        return parseData(r.data, Transaction.fromJson);
      });

  @override
  Future<Transaction> update(
    String groupId,
    String id, {
    required int version,
    int? amountPaise,
    String? categoryId,
    DateTime? date,
    String? description,
  }) =>
      _run(() async {
        final r = await _dio.patch<Object?>(
          ApiEndpoints.groupTransaction(groupId, id),
          data: <String, dynamic>{
            'version': version,
            if (amountPaise != null) 'amount': paiseToWire(amountPaise),
            if (categoryId != null) 'categoryId': categoryId,
            if (date != null) 'txnDate': isoDate(date),
            if (description != null) 'description': description.trim(),
          },
        );
        return parseData(r.data, Transaction.fromJson);
      });

  @override
  Future<void> delete(String groupId, String id) => _run(() async {
        await _dio.delete<Object?>(ApiEndpoints.groupTransaction(groupId, id));
      });

  @override
  Future<TransactionSummary> summary(
          String groupId, DateTime from, DateTime to) =>
      _run(() async {
        final r = await _dio.get<Object?>(
          ApiEndpoints.groupTransactionsSummary(groupId),
          queryParameters: <String, dynamic>{
            'from': isoDate(from),
            'to': isoDate(to),
          },
        );
        return parseData(r.data, TransactionSummary.fromJson);
      });
}

/// The repository the app uses. Tests override it with `MockTransactionsRepository`.
final Provider<TransactionsRepository> transactionsRepositoryProvider =
    Provider<TransactionsRepository>(
  (Ref ref) {
    if (ref.watch(dataSourceProvider) == DataSource.local) return ref.watch(localTransactionsRepositoryProvider);
    final http = HttpTransactionsRepository(ref.watch(dioProvider));
    final scope = ref.watch(activeOnlineSessionProvider.select((s) => s?.profileId));
    // The web and development builds have no profile to keep a queue for.
    if (scope == null) return http;
    return SyncingTransactionsRepository(
      http,
      Outbox(ref.watch(offlineCacheProvider), scope,
          onChanged: () => ref.read(outboxRevisionProvider.notifier).state++),
      categoryName: (groupId, categoryId) async {
        try {
          final list = await ref.read(categoriesRepositoryProvider).list(groupId);
          for (final top in list.categories) {
            for (final c in <Category>[top, ...top.children]) {
              if (c.id == categoryId) return c.name;
            }
          }
        } catch (_) {
          // The name is only for show.
        }
        return null;
      },
    );
  },
);
