import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/features/categories/data/category_failure.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Categories API (docs/categories/CATEGORIES_API.md), always inside one group. Every method throws a
/// [CategoryFailure] on an API or network error.
abstract class CategoriesRepository {
  /// The tree plus per-type counts of top-level categories.
  Future<CategoryList> list(
    String groupId, {
    CategoryType? type,
    bool includeHidden = false,
    bool includeArchived = false,
  });

  /// ADMIN, EDITOR. [parentId] makes a sub-category (the parent must be top-level and of the same [type]).
  Future<Category> create(
    String groupId, {
    required String name,
    required CategoryType type,
    String? parentId,
    String? icon,
    String? color,
  });

  /// ADMIN, EDITOR. Custom categories take [name], [icon], [color], [parentId] or [makeTopLevel]; system categories
  /// only [displayName], [icon] and [color] (the group's override). A null argument leaves the value alone, a blank
  /// string clears it (removes the override). An empty patch is a 400.
  Future<Category> update(
    String groupId,
    String id, {
    String? name,
    String? displayName,
    String? icon,
    String? color,
    String? parentId,
    bool makeTopLevel = false,
  });

  Future<Category> hide(String groupId, String id);
  Future<Category> unhide(String groupId, String id);
  Future<Category> archive(String groupId, String id);
  Future<Category> restore(String groupId, String id);

  /// Custom, never used, no sub-categories (409 otherwise).
  Future<void> delete(String groupId, String id);
}

/// Real implementation over the shared authenticated Dio client (Bearer token and refresh come from the
/// interceptor).
class HttpCategoriesRepository implements CategoriesRepository {
  const HttpCategoriesRepository(this._dio);

  final Dio _dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapCategoryError(e);
    }
  }

  Future<Category> _action(String groupId, String id, String action) =>
      _run(() async {
        final r = await _dio.post<Object?>(
            ApiEndpoints.groupCategoryAction(groupId, id, action));
        return parseData(r.data, Category.fromJson);
      });

  @override
  Future<CategoryList> list(
    String groupId, {
    CategoryType? type,
    bool includeHidden = false,
    bool includeArchived = false,
  }) =>
      _run(() async {
        final r = await _dio.get<Object?>(
          ApiEndpoints.groupCategories(groupId),
          queryParameters: <String, dynamic>{
            if (type != null) 'type': type.apiValue,
            'includeHidden': includeHidden,
            'includeArchived': includeArchived,
          },
        );
        return parseData(r.data, CategoryList.fromJson);
      });

  @override
  Future<Category> create(
    String groupId, {
    required String name,
    required CategoryType type,
    String? parentId,
    String? icon,
    String? color,
  }) =>
      _run(() async {
        final r = await _dio.post<Object?>(
          ApiEndpoints.groupCategories(groupId),
          data: <String, dynamic>{
            'name': name,
            'type': type.apiValue,
            if (parentId != null) 'parentId': parentId,
            if (icon != null) 'icon': icon,
            if (color != null) 'color': color,
          },
        );
        return parseData(r.data, Category.fromJson);
      });

  @override
  Future<Category> update(
    String groupId,
    String id, {
    String? name,
    String? displayName,
    String? icon,
    String? color,
    String? parentId,
    bool makeTopLevel = false,
  }) =>
      _run(() async {
        final r = await _dio.patch<Object?>(
          ApiEndpoints.groupCategory(groupId, id),
          data: <String, dynamic>{
            if (name != null) 'name': name,
            if (displayName != null) 'displayName': displayName,
            if (icon != null) 'icon': icon,
            if (color != null) 'color': color,
            if (parentId != null) 'parentId': parentId,
            if (makeTopLevel) 'makeTopLevel': true,
          },
        );
        return parseData(r.data, Category.fromJson);
      });

  @override
  Future<Category> hide(String groupId, String id) =>
      _action(groupId, id, 'hide');

  @override
  Future<Category> unhide(String groupId, String id) =>
      _action(groupId, id, 'unhide');

  @override
  Future<Category> archive(String groupId, String id) =>
      _action(groupId, id, 'archive');

  @override
  Future<Category> restore(String groupId, String id) =>
      _action(groupId, id, 'restore');

  @override
  Future<void> delete(String groupId, String id) => _run(() async {
        await _dio.delete<Object?>(ApiEndpoints.groupCategory(groupId, id));
      });
}

/// The repository the app uses. Tests override it with `MockCategoriesRepository`.
final Provider<CategoriesRepository> categoriesRepositoryProvider =
    Provider<CategoriesRepository>(
  (Ref ref) => ref.watch(dataSourceProvider) == DataSource.local
      ? ref.watch(localCategoriesRepositoryProvider)
      : HttpCategoriesRepository(ref.watch(dioProvider)),
);
