import 'package:dio/dio.dart';
import 'package:spenticals/core/offline/offline_cache.dart';

/// True when the request never reached an answer from the server (no connection, timeout).
bool isNoConnection(DioException e) => e.response == null && e.type != DioExceptionType.cancel;

/// Keeps every successful GET of an online profile and answers with it when the server cannot be reached.
/// [onReachable] is told whether the last request got through.
class OfflineCacheInterceptor extends Interceptor {
  OfflineCacheInterceptor({required this.cache, required this.scope, this.onReachable});

  final OfflineCache cache;
  final String scope;
  final void Function(bool reachable)? onReachable;

  /// Codes and passwords never belong in a cache, and photos are too big for it.
  bool _keeps(RequestOptions o) =>
      o.method == 'GET' && o.responseType == ResponseType.json && !o.path.contains('/auth/');

  static String keyOf(RequestOptions o) {
    final query = o.queryParameters.entries.map((e) => '${e.key}=${e.value}').toList()..sort();
    return query.isEmpty ? o.path : '${o.path}?${query.join('&')}';
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) async {
    onReachable?.call(true);
    if (_keeps(response.requestOptions) && response.statusCode == 200) {
      try {
        await cache.saveResponse(scope, keyOf(response.requestOptions), response.data);
      } catch (_) {
        // A full or unavailable store must never break a request that worked.
      }
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (!isNoConnection(err)) {
      onReachable?.call(true);
      return handler.next(err);
    }
    onReachable?.call(false);
    if (_keeps(err.requestOptions)) {
      final saved = await cache.readResponse(scope, keyOf(err.requestOptions));
      if (saved != null) {
        return handler.resolve(Response<dynamic>(requestOptions: err.requestOptions, statusCode: 200, data: saved));
      }
    }
    handler.next(err);
  }
}
