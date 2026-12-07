import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Plans and Budget allocations API (docs/plans/PLANS_API.md), always inside one group. Money is integer paise
/// on this side. Every method throws a [PlanFailure] on an API or network error.
abstract class PlansRepository {
  /// Any member. Newest month first; [month] filters to one month; archived plans only with [includeArchived].
  Future<List<Plan>> list(
    String groupId, {
    PlanMonth? month,
    bool includeArchived = false,
  });

  /// ADMIN, EDITOR. [totalPaise] and [name] are optional (the server defaults them). With [copyFromPrevious] the
  /// total and allocations of the previous month's active plan are copied (the response carries `copiedAllocations`
  /// and `skippedAllocations`).
  Future<Plan> create(
    String groupId, {
    required PlanMonth month,
    int? totalPaise,
    String? name,
    bool copyFromPrevious = false,
  });

  Future<Plan> get(String groupId, String planId);

  /// ADMIN, EDITOR. At least one of [name] and [totalPaise] (an empty patch is a 400).
  Future<Plan> update(String groupId, String planId,
      {String? name, int? totalPaise});

  /// ADMIN, EDITOR. Idempotent. Frees the month.
  Future<Plan> archive(String groupId, String planId);

  /// ADMIN, EDITOR. Idempotent; 409 while the month has another active plan.
  Future<Plan> restore(String groupId, String planId);

  /// ADMIN, EDITOR. 409 when transactions exist.
  Future<void> delete(String groupId, String planId);

  Future<AllocationList> allocations(String groupId, String planId);

  /// ADMIN, EDITOR. The bulk replace: [allocations] is the complete new set (missing categories are removed, an
  /// empty list clears all). [totalPaise] changes the plan total in the same transaction and is what the sum is
  /// checked against. Atomic.
  Future<AllocationList> replaceAllocations(
    String groupId,
    String planId,
    List<AllocationDraft> allocations, {
    int? totalPaise,
  });

  /// ADMIN, EDITOR. Upserts one allocation; a null [thresholdPct] resets to the default 80.
  Future<Allocation> upsertAllocation(
    String groupId,
    String planId,
    String categoryId, {
    required int amountPaise,
    int? thresholdPct,
  });

  /// ADMIN, EDITOR. 404 when the category has no allocation.
  Future<Allocation> setThreshold(
      String groupId, String planId, String categoryId, int thresholdPct);

  /// ADMIN, EDITOR. 404 when absent.
  Future<void> deleteAllocation(
      String groupId, String planId, String categoryId);

  /// Any member. The numbers of the Budget screen for one plan.
  Future<PlanSummary> summary(String groupId, String planId);

  /// Any member. The summary of the ACTIVE plan of [month] (null: the server's current month). Throws a
  /// [PlanNotFoundFailure] with `isNoPlanForMonth` when there is none.
  Future<PlanSummary> current(String groupId, {PlanMonth? month});
}

/// Real implementation over the shared authenticated Dio client (Bearer token and refresh come from the
/// interceptor).
class HttpPlansRepository implements PlansRepository {
  const HttpPlansRepository(this._dio);

  final Dio _dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapPlanError(e);
    }
  }

  Future<Plan> _action(String groupId, String planId, String action) =>
      _run(() async {
        final r = await _dio.post<Object?>(
            ApiEndpoints.groupPlanAction(groupId, planId, action));
        return parseData(r.data, Plan.fromJson);
      });

  @override
  Future<List<Plan>> list(
    String groupId, {
    PlanMonth? month,
    bool includeArchived = false,
  }) =>
      _run(() async {
        final r = await _dio.get<Object?>(
          ApiEndpoints.groupPlans(groupId),
          queryParameters: <String, dynamic>{
            if (month != null) 'month': month.period,
            'includeArchived': includeArchived,
          },
        );
        return parseDataList(r.data, Plan.fromJson);
      });

  @override
  Future<Plan> create(
    String groupId, {
    required PlanMonth month,
    int? totalPaise,
    String? name,
    bool copyFromPrevious = false,
  }) =>
      _run(() async {
        final r = await _dio.post<Object?>(
          ApiEndpoints.groupPlans(groupId),
          data: <String, dynamic>{
            'year': month.year,
            'month': month.month,
            if (totalPaise != null) 'totalAmount': paiseToWire(totalPaise),
            if (name != null) 'name': name,
            if (copyFromPrevious) 'copyFromPrevious': true,
          },
        );
        return parseData(r.data, Plan.fromJson);
      });

  @override
  Future<Plan> get(String groupId, String planId) => _run(() async {
        final r =
            await _dio.get<Object?>(ApiEndpoints.groupPlan(groupId, planId));
        return parseData(r.data, Plan.fromJson);
      });

  @override
  Future<Plan> update(String groupId, String planId,
          {String? name, int? totalPaise}) =>
      _run(() async {
        final r = await _dio.patch<Object?>(
          ApiEndpoints.groupPlan(groupId, planId),
          data: <String, dynamic>{
            if (name != null) 'name': name,
            if (totalPaise != null) 'totalAmount': paiseToWire(totalPaise),
          },
        );
        return parseData(r.data, Plan.fromJson);
      });

  @override
  Future<Plan> archive(String groupId, String planId) =>
      _action(groupId, planId, 'archive');

  @override
  Future<Plan> restore(String groupId, String planId) =>
      _action(groupId, planId, 'restore');

  @override
  Future<void> delete(String groupId, String planId) => _run(() async {
        await _dio.delete<Object?>(ApiEndpoints.groupPlan(groupId, planId));
      });

  @override
  Future<AllocationList> allocations(String groupId, String planId) =>
      _run(() async {
        final r = await _dio
            .get<Object?>(ApiEndpoints.groupPlanAllocations(groupId, planId));
        return parseData(r.data, AllocationList.fromJson);
      });

  @override
  Future<AllocationList> replaceAllocations(
    String groupId,
    String planId,
    List<AllocationDraft> allocations, {
    int? totalPaise,
  }) =>
      _run(() async {
        final r = await _dio.put<Object?>(
          ApiEndpoints.groupPlanAllocations(groupId, planId),
          data: <String, dynamic>{
            'allocations': <Map<String, dynamic>>[
              for (final a in allocations) a.toJson(),
            ],
            if (totalPaise != null) 'totalAmount': paiseToWire(totalPaise),
          },
        );
        return parseData(r.data, AllocationList.fromJson);
      });

  @override
  Future<Allocation> upsertAllocation(
    String groupId,
    String planId,
    String categoryId, {
    required int amountPaise,
    int? thresholdPct,
  }) =>
      _run(() async {
        final r = await _dio.put<Object?>(
          ApiEndpoints.groupPlanAllocation(groupId, planId, categoryId),
          data: <String, dynamic>{
            'amount': paiseToWire(amountPaise),
            if (thresholdPct != null) 'alertThresholdPct': thresholdPct,
          },
        );
        return parseData(r.data, Allocation.fromJson);
      });

  @override
  Future<Allocation> setThreshold(
          String groupId, String planId, String categoryId, int thresholdPct) =>
      _run(() async {
        final r = await _dio.patch<Object?>(
          ApiEndpoints.groupPlanAllocation(groupId, planId, categoryId),
          data: <String, dynamic>{'alertThresholdPct': thresholdPct},
        );
        return parseData(r.data, Allocation.fromJson);
      });

  @override
  Future<void> deleteAllocation(
          String groupId, String planId, String categoryId) =>
      _run(() async {
        await _dio.delete<Object?>(
            ApiEndpoints.groupPlanAllocation(groupId, planId, categoryId));
      });

  @override
  Future<PlanSummary> summary(String groupId, String planId) => _run(() async {
        final r = await _dio
            .get<Object?>(ApiEndpoints.groupPlanSummary(groupId, planId));
        return parseData(r.data, PlanSummary.fromJson);
      });

  @override
  Future<PlanSummary> current(String groupId, {PlanMonth? month}) =>
      _run(() async {
        final r = await _dio.get<Object?>(
          ApiEndpoints.groupPlansCurrent(groupId),
          queryParameters: <String, dynamic>{
            if (month != null) 'month': month.period,
          },
        );
        return parseData(r.data, PlanSummary.fromJson);
      });
}

/// The repository the app uses. Tests override it with `MockPlansRepository`.
final Provider<PlansRepository> plansRepositoryProvider =
    Provider<PlansRepository>(
  (Ref ref) => ref.watch(dataSourceProvider) == DataSource.local
      ? ref.watch(localPlansRepositoryProvider)
      : HttpPlansRepository(ref.watch(dioProvider)),
);
