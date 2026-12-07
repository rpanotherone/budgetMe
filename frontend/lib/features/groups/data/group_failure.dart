import 'package:spenticals/core/network/api_error_message.dart';
import 'package:dio/dio.dart';

/// A typed Groups API error (docs/groups/GROUPS_API.md, "Error cases"). [message] is the server's message where
/// it is meant for people (400, 409, 429) and a friendly fixed text otherwise. `toString` is the message, so the
/// shared `apiErrorMessage` / `AsyncValueView` show it as is.
sealed class GroupFailure implements Exception {
  const GroupFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 400: validation (blank or overlong name, unknown role, ...).
class GroupValidationFailure extends GroupFailure {
  const GroupValidationFailure(super.message);
}

/// 401 that survived the token refresh: the session is over (the interceptor already signs the user out).
class GroupUnauthenticatedFailure extends GroupFailure {
  const GroupUnauthenticatedFailure()
      : super('Your session has expired. Please log in again.');
}

/// 403: a member whose role is too low.
class GroupForbiddenFailure extends GroupFailure {
  const GroupForbiddenFailure(super.message);
}

/// 404: not a member, unknown or archived group; unknown member; invalid invite code. The server answers all of
/// them the same way, so callers choose their own wording where it matters.
class GroupNotFoundFailure extends GroupFailure {
  const GroupNotFoundFailure(super.message);
}

/// 409: last admin, personal group, ... The server message says what to do.
class GroupConflictFailure extends GroupFailure {
  const GroupConflictFailure(super.message);
}

/// 429 on join, with the `Retry-After` wait in seconds when the server sent one.
class GroupRateLimitedFailure extends GroupFailure {
  const GroupRateLimitedFailure(super.message, {this.retryAfterSeconds});

  final int? retryAfterSeconds;
}

/// Network failures, 5xx and anything unexpected.
class GroupUnavailableFailure extends GroupFailure {
  const GroupUnavailableFailure(super.message);
}

const String _forbiddenDefault =
    'You do not have permission to do this in this group.';
const String _notFoundDefault = 'Group not found.';
const String _conflictDefault =
    'That cannot be done right now. Refresh and try again.';

String? _serverMessage(Object? data) {
  if (data is Map) {
    final m = data['message'];
    if (m is String && m.trim().isNotEmpty) return m.trim();
  }
  return null;
}

/// Maps a [DioException] from a groups call to a [GroupFailure].
GroupFailure mapGroupError(DioException error) {
  final status = error.response?.statusCode;
  final server = _serverMessage(error.response?.data);
  return switch (status) {
    400 => GroupValidationFailure(server ?? 'Check the details and try again.'),
    401 => const GroupUnauthenticatedFailure(),
    403 => GroupForbiddenFailure(server ?? _forbiddenDefault),
    404 => GroupNotFoundFailure(server ?? _notFoundDefault),
    409 => GroupConflictFailure(server ?? _conflictDefault),
    429 => GroupRateLimitedFailure(
        server ?? 'Too many attempts. Try again later.',
        retryAfterSeconds: retryAfterSeconds(error),
      ),
    _ => GroupUnavailableFailure(apiErrorMessage(error)),
  };
}
