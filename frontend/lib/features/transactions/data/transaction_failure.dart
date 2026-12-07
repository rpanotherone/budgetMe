import 'package:spenticals/core/network/api_error_message.dart';
import 'package:dio/dio.dart';

/// A typed Transactions API error (docs/transactions/TRANSACTIONS_API.md, "Errors"). `toString` is the message.
sealed class TransactionFailure implements Exception {
  const TransactionFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 400: amount, date, description, type rules, bad filter or paging values, empty patch.
class TransactionValidationFailure extends TransactionFailure {
  const TransactionValidationFailure(super.message);
}

/// 401 that survived the token refresh.
class TransactionUnauthenticatedFailure extends TransactionFailure {
  const TransactionUnauthenticatedFailure()
      : super('Your session has expired. Please log in again.');
}

/// 403: a VIEWER wrote, or an EDITOR touched someone else's transaction.
class TransactionForbiddenFailure extends TransactionFailure {
  const TransactionForbiddenFailure(super.message);
}

/// 404: `Group not found`, `Transaction not found` or `Category not found` (no error codes: told apart by the
/// leading word of the message).
class TransactionNotFoundFailure extends TransactionFailure {
  const TransactionNotFoundFailure(super.message);

  String get _m => message.toLowerCase();

  bool get isGroupMissing => _m.startsWith('group');
  bool get isCategoryMissing => _m.startsWith('category');
  bool get isTransactionMissing => _m.startsWith('transaction');
}

/// 409: the transaction was changed by someone else (stale `version`), or the category is archived or hidden.
class TransactionConflictFailure extends TransactionFailure {
  const TransactionConflictFailure(super.message);

  /// `This transaction was changed by someone else. Reload it and try again`.
  bool get isStale => message.toLowerCase().contains('changed by someone else');
}

/// Network failures, 5xx and anything unexpected.
class TransactionUnavailableFailure extends TransactionFailure {
  const TransactionUnavailableFailure(super.message);
}

String? _serverMessage(Object? data) {
  if (data is Map) {
    final m = data['message'];
    if (m is String && m.trim().isNotEmpty) return m.trim();
  }
  return null;
}

/// Maps a [DioException] from a transactions call to a [TransactionFailure].
TransactionFailure mapTransactionError(DioException error) {
  final status = error.response?.statusCode;
  final server = _serverMessage(error.response?.data);
  return switch (status) {
    400 => TransactionValidationFailure(
        server ?? 'Check the details and try again.'),
    401 => const TransactionUnauthenticatedFailure(),
    403 => TransactionForbiddenFailure(server ??
        'You do not have permission to change transactions in this group.'),
    404 => TransactionNotFoundFailure(server ?? 'Transaction not found'),
    409 => TransactionConflictFailure(
        server ?? 'That cannot be done right now. Refresh and try again.'),
    _ => TransactionUnavailableFailure(apiErrorMessage(error)),
  };
}
