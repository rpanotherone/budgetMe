import 'package:spenticals/core/network/api_error_message.dart';
import 'package:dio/dio.dart';

/// A typed Categories API error (docs/categories/CATEGORIES_API.md, "Errors"). [message] is the server's message
/// where it is meant for people (400, 409) and a friendly fixed text otherwise. `toString` is the message, so the
/// shared `apiErrorMessage` / `AsyncValueView` show it as is.
sealed class CategoryFailure implements Exception {
  const CategoryFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 400: bad name, icon, colour or type, empty patch, depth or type violation.
class CategoryValidationFailure extends CategoryFailure {
  const CategoryValidationFailure(super.message);
}

/// 401 that survived the token refresh.
class CategoryUnauthenticatedFailure extends CategoryFailure {
  const CategoryUnauthenticatedFailure()
      : super('Your session has expired. Please log in again.');
}

/// 403: a VIEWER tried to write.
class CategoryForbiddenFailure extends CategoryFailure {
  const CategoryForbiddenFailure(super.message);
}

/// 404: the group is gone for this user (`Group not found`) or the category / parent does not exist.
class CategoryNotFoundFailure extends CategoryFailure {
  const CategoryNotFoundFailure(super.message);

  /// The API has no error codes: `Group not found` (not a member, unknown or archived group) starts with "group",
  /// `Category not found` and `Parent category not found` do not.
  bool get isGroupMissing => message.toLowerCase().startsWith('group');
}

/// 409: duplicate name, category in use, has sub-categories, archived, ... The server message says what to do.
class CategoryConflictFailure extends CategoryFailure {
  const CategoryConflictFailure(super.message);
}

/// Network failures, 5xx and anything unexpected.
class CategoryUnavailableFailure extends CategoryFailure {
  const CategoryUnavailableFailure(super.message);
}

const String _forbiddenDefault =
    'You do not have permission to change categories in this group.';
const String _notFoundDefault = 'Category not found.';
const String _conflictDefault =
    'That cannot be done right now. Refresh and try again.';

String? _serverMessage(Object? data) {
  if (data is Map) {
    final m = data['message'];
    if (m is String && m.trim().isNotEmpty) return m.trim();
  }
  return null;
}

/// Maps a [DioException] from a categories call to a [CategoryFailure].
CategoryFailure mapCategoryError(DioException error) {
  final status = error.response?.statusCode;
  final server = _serverMessage(error.response?.data);
  return switch (status) {
    400 =>
      CategoryValidationFailure(server ?? 'Check the details and try again.'),
    401 => const CategoryUnauthenticatedFailure(),
    403 => CategoryForbiddenFailure(server ?? _forbiddenDefault),
    404 => CategoryNotFoundFailure(server ?? _notFoundDefault),
    409 => CategoryConflictFailure(server ?? _conflictDefault),
    _ => CategoryUnavailableFailure(apiErrorMessage(error)),
  };
}
