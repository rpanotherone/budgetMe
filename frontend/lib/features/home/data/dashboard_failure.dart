import 'package:spenticals/core/network/api_error_message.dart';
import 'package:dio/dio.dart';

/// A typed Dashboard API error (docs/home/HOME_API.md, "Errors"). `toString` is the message.
sealed class DashboardFailure implements Exception {
  const DashboardFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 400: malformed month or group id.
class DashboardValidationFailure extends DashboardFailure {
  const DashboardValidationFailure(super.message);
}

/// 401 that survived the token refresh.
class DashboardUnauthenticatedFailure extends DashboardFailure {
  const DashboardUnauthenticatedFailure()
      : super('Your session has expired. Please log in again.');
}

/// 404 `Group not found` (not a member, unknown or archived group; the only 404 of this endpoint).
class DashboardNotFoundFailure extends DashboardFailure {
  const DashboardNotFoundFailure(super.message);

  bool get isGroupMissing => message.toLowerCase().startsWith('group');
}

/// Network failures, 5xx and anything unexpected.
class DashboardUnavailableFailure extends DashboardFailure {
  const DashboardUnavailableFailure(super.message);
}

String? _serverMessage(Object? data) {
  if (data is Map) {
    final m = data['message'];
    if (m is String && m.trim().isNotEmpty) return m.trim();
  }
  return null;
}

/// Maps a [DioException] from the dashboard call to a [DashboardFailure].
DashboardFailure mapDashboardError(DioException error) {
  final status = error.response?.statusCode;
  final server = _serverMessage(error.response?.data);
  return switch (status) {
    400 =>
      DashboardValidationFailure(server ?? 'Check the details and try again.'),
    401 => const DashboardUnauthenticatedFailure(),
    404 => DashboardNotFoundFailure(server ?? 'Group not found'),
    _ => DashboardUnavailableFailure(apiErrorMessage(error)),
  };
}
