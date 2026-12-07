import 'package:spenticals/core/network/api_error_message.dart';
import 'package:dio/dio.dart';

/// A typed Plans API error (docs/plans/PLANS_API.md, "Errors"). [message] is the server's message where it is meant
/// for people (400, 404, 409) and a friendly fixed text otherwise. `toString` is the message.
sealed class PlanFailure implements Exception {
  const PlanFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 400: bad month, total, amount, threshold, name, duplicate category, income category, empty patch.
class PlanValidationFailure extends PlanFailure {
  const PlanValidationFailure(super.message);
}

/// 401 that survived the token refresh.
class PlanUnauthenticatedFailure extends PlanFailure {
  const PlanUnauthenticatedFailure()
      : super('Your session has expired. Please log in again.');
}

/// 403: a VIEWER tried to write.
class PlanForbiddenFailure extends PlanFailure {
  const PlanForbiddenFailure(super.message);
}

/// 404: `Group not found`, `Plan not found`, `Category not found`, `Allocation not found`,
/// `No plan for this month` or `There is no plan for the previous month to copy from`. The API has no error codes,
/// so the kinds are told apart by the message.
class PlanNotFoundFailure extends PlanFailure {
  const PlanNotFoundFailure(super.message);

  String get _m => message.toLowerCase();

  /// The user lost the group (not a member, unknown or archived group).
  bool get isGroupMissing => _m.startsWith('group');

  /// `No plan for this month`: the month simply has no active plan (a normal empty state, not an error).
  bool get isNoPlanForMonth => _m.startsWith('no plan');

  /// `There is no plan for the previous month to copy from`.
  bool get isNoPreviousPlan => _m.contains('previous month');

  /// `Plan not found` (deleted by someone else).
  bool get isPlanMissing => _m.startsWith('plan');

  /// `Category not found`.
  bool get isCategoryMissing => _m.startsWith('category');
}

/// 409: month already has a plan, allocations above the total, total below allocated, archived plan, archived or
/// hidden category, parent and child both allocated, delete with transactions. The server message says what to do.
class PlanConflictFailure extends PlanFailure {
  const PlanConflictFailure(super.message);
}

/// Network failures, 5xx and anything unexpected.
class PlanUnavailableFailure extends PlanFailure {
  const PlanUnavailableFailure(super.message);
}

const String _forbiddenDefault =
    'You do not have permission to change plans in this group.';
const String _notFoundDefault = 'Plan not found.';
const String _conflictDefault =
    'That cannot be done right now. Refresh and try again.';

String? _serverMessage(Object? data) {
  if (data is Map) {
    final m = data['message'];
    if (m is String && m.trim().isNotEmpty) return m.trim();
  }
  return null;
}

/// Maps a [DioException] from a plans call to a [PlanFailure].
PlanFailure mapPlanError(DioException error) {
  final status = error.response?.statusCode;
  final server = _serverMessage(error.response?.data);
  return switch (status) {
    400 => PlanValidationFailure(server ?? 'Check the details and try again.'),
    401 => const PlanUnauthenticatedFailure(),
    403 => PlanForbiddenFailure(server ?? _forbiddenDefault),
    404 => PlanNotFoundFailure(server ?? _notFoundDefault),
    409 => PlanConflictFailure(server ?? _conflictDefault),
    _ => PlanUnavailableFailure(apiErrorMessage(error)),
  };
}
