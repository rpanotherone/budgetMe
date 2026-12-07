import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/home/data/dashboard_failure.dart';
import 'package:spenticals/features/home/data/dashboard_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Dashboard API (docs/home/HOME_API.md): one read per Home render. Throws a [DashboardFailure] on an API or
/// network error.
abstract class DashboardRepository {
  /// Any member (VIEWER included). [month] defaults to the server month; Home always passes it.
  Future<Dashboard> load(String groupId, {PlanMonth? month});
}

/// Real implementation over the shared authenticated Dio client.
class HttpDashboardRepository implements DashboardRepository {
  const HttpDashboardRepository(this._dio);

  final Dio _dio;

  @override
  Future<Dashboard> load(String groupId, {PlanMonth? month}) async {
    try {
      final r = await _dio.get<Object?>(
        ApiEndpoints.groupDashboard(groupId),
        queryParameters: <String, dynamic>{
          if (month != null) 'month': month.period,
        },
      );
      return parseData(r.data, Dashboard.fromJson);
    } on DioException catch (e) {
      throw mapDashboardError(e);
    }
  }
}

/// The repository the app uses. Tests override it with `MockDashboardRepository`.
final Provider<DashboardRepository> dashboardRepositoryProvider =
    Provider<DashboardRepository>(
  (Ref ref) => ref.watch(dataSourceProvider) == DataSource.local
      ? ref.watch(localDashboardRepositoryProvider)
      : HttpDashboardRepository(ref.watch(dioProvider)),
);
