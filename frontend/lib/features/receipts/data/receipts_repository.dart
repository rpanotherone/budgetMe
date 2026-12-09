
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';

/// Largest photo that can be attached (the server has the same limit).
const int maxReceiptBytes = 2 * 1024 * 1024;

/// `image/jpeg` or `image/png`, read from the bytes; null for anything else.
String? receiptContentType(Uint8List b) {
  if (b.length > 3 && b[0] == 0xff && b[1] == 0xd8 && b[2] == 0xff) return 'image/jpeg';
  if (b.length > 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4e && b[3] == 0x47) return 'image/png';
  return null;
}

/// Throws a [TransactionValidationFailure] that says why [bytes] cannot be attached.
String checkReceipt(Uint8List bytes) {
  if (bytes.length > maxReceiptBytes) throw const TransactionValidationFailure('The photo is larger than 2 MB');
  final type = receiptContentType(bytes);
  if (type == null) throw const TransactionValidationFailure('Only JPEG and PNG photos can be attached');
  return type;
}

/// One photo per transaction.
abstract class ReceiptsRepository {
  /// Null when there is none.
  Future<Uint8List?> get(String groupId, String transactionId);

  /// Adds or replaces.
  Future<void> save(String groupId, String transactionId, Uint8List bytes);
  Future<void> delete(String groupId, String transactionId);
}

class HttpReceiptsRepository implements ReceiptsRepository {
  const HttpReceiptsRepository(this._dio);

  final Dio _dio;

  static String _path(String groupId, String transactionId) =>
      '${ApiEndpoints.groupTransactions(groupId)}/$transactionId/receipt';

  @override
  Future<Uint8List?> get(String groupId, String transactionId) async {
    try {
      final r = await _dio.get<List<int>>(_path(groupId, transactionId),
          options: Options(responseType: ResponseType.bytes));
      return Uint8List.fromList(r.data!);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw mapTransactionError(e);
    }
  }

  @override
  Future<void> save(String groupId, String transactionId, Uint8List bytes) async {
    final type = checkReceipt(bytes);
    try {
      await _dio.put<Object?>(
        _path(groupId, transactionId),
        data: Stream<List<int>>.value(bytes),
        options: Options(contentType: type, headers: <String, Object>{Headers.contentLengthHeader: bytes.length}),
      );
    } on DioException catch (e) {
      throw mapTransactionError(e);
    }
  }

  @override
  Future<void> delete(String groupId, String transactionId) async {
    try {
      await _dio.delete<Object?>(_path(groupId, transactionId));
    } on DioException catch (e) {
      throw mapTransactionError(e);
    }
  }
}

/// Photos of an on-device profile live in its database, so backups include them.
class LocalReceiptsRepository implements ReceiptsRepository {
  LocalReceiptsRepository(this._db);

  final AppDatabase _db;

  Future<void> _require(String groupId, String transactionId) async {
    final row = await (_db.select(_db.transactions)
          ..where((t) => t.id.equals(transactionId) & t.groupId.equals(groupId) & t.deletedAt.isNull()))
        .getSingleOrNull();
    if (row == null) throw const TransactionNotFoundFailure('Transaction not found');
  }

  @override
  Future<Uint8List?> get(String groupId, String transactionId) async {
    await _require(groupId, transactionId);
    final row = await (_db.select(_db.receipts)..where((r) => r.transactionId.equals(transactionId)))
        .getSingleOrNull();
    return row?.bytes;
  }

  @override
  Future<void> save(String groupId, String transactionId, Uint8List bytes) async {
    final type = checkReceipt(bytes);
    await _db.transaction(() async {
      await _require(groupId, transactionId);
      await (_db.delete(_db.receipts)..where((r) => r.transactionId.equals(transactionId))).go();
      final id = _db.newId();
      final now = _db.nowMs();
      await _db.into(_db.receipts).insert(ReceiptsCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            transactionId: transactionId,
            contentType: type,
            bytes: bytes,
          ));
      await _db.logChange('receipt', id, 'insert');
    });
  }

  @override
  Future<void> delete(String groupId, String transactionId) async {
    await _require(groupId, transactionId);
    await (_db.delete(_db.receipts)..where((r) => r.transactionId.equals(transactionId))).go();
  }
}

final Provider<ReceiptsRepository> receiptsRepositoryProvider = Provider<ReceiptsRepository>((Ref ref) {
  if (ref.watch(dataSourceProvider) != DataSource.local) {
    return HttpReceiptsRepository(ref.watch(dioProvider));
  }
  final session = ref.watch(activeLocalSessionProvider);
  if (session == null) throw StateError('No local profile is unlocked');
  return LocalReceiptsRepository(session.database);
});

/// The photo of one transaction, keyed by (group id, transaction id).
final AutoDisposeFutureProviderFamily<Uint8List?, (String, String)> receiptProvider = FutureProvider.autoDispose
    .family<Uint8List?, (String, String)>((ref, key) => ref.watch(receiptsRepositoryProvider).get(key.$1, key.$2));
