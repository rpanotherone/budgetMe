import 'dart:async';

import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/security/token_store.dart';
import 'package:dio/dio.dart';

const String _retriedKey = 'auth_retried';

/// Attaches the Bearer token, and on a 401 performs a single-flight token
/// refresh and retries the original request once.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required Dio dio,
    required Dio refreshDio,
    required TokenStore tokens,
    required Future<void> Function() onSessionExpired,
  })  : _dio = dio,
        _refreshDio = refreshDio,
        _tokens = tokens,
        _onSessionExpired = onSessionExpired;

  static const Set<String> _authPaths = <String>{
    ApiEndpoints.authRegister,
    ApiEndpoints.authLogin,
    ApiEndpoints.authOtpSend,
    ApiEndpoints.authOtpVerify,
    ApiEndpoints.authPasswordForgot,
    ApiEndpoints.authPasswordReset,
    ApiEndpoints.authRefreshToken,
    ApiEndpoints.authLogout,
  };

  final Dio _dio;
  final Dio _refreshDio;
  final TokenStore _tokens;
  final Future<void> Function() _onSessionExpired;

  Future<String?>? _refreshing;

  static bool isAuthEndpoint(String path) =>
      _authPaths.any((String p) => path == p || path.endsWith(p));

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!isAuthEndpoint(options.path) &&
        !options.headers.containsKey('Authorization')) {
      final token = await _tokens.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    if (err.response?.statusCode != 401 ||
        isAuthEndpoint(request.path) ||
        request.extra[_retriedKey] == true) {
      handler.next(err);
      return;
    }

    final usedHeader = request.headers['Authorization'];
    final current = await _tokens.readAccessToken();
    String? newToken;
    if (current != null &&
        current.isNotEmpty &&
        usedHeader != null &&
        usedHeader != 'Bearer $current') {
      // Another request already refreshed the token; just retry with it.
      newToken = current;
    } else {
      newToken = await (_refreshing ??= _refresh().whenComplete(() {
        _refreshing = null;
      }));
    }

    if (newToken == null) {
      handler.next(err);
      return;
    }

    request.extra[_retriedKey] = true;
    request.headers['Authorization'] = 'Bearer $newToken';
    try {
      handler.resolve(await _dio.fetch<dynamic>(request));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  /// Returns the new access token, or null if the refresh did not succeed.
  Future<String?> _refresh() async {
    try {
      final refreshToken = await _tokens.readRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        await _expire();
        return null;
      }
      final response = await _refreshDio.post<Map<String, dynamic>>(
        ApiEndpoints.authRefreshToken,
        data: <String, dynamic>{'refreshToken': refreshToken},
      );
      final data = unwrapData(response.data);
      final access = data['accessToken'] as String;
      final refresh = data['refreshToken'] as String;
      final expires = DateTime.parse(data['accessTokenExpiresAt'] as String);
      await _tokens.saveTokens(
        accessToken: access,
        refreshToken: refresh,
        accessTokenExpiresAt: expires,
      );
      return access;
    } on DioException catch (e) {
      // Only an explicit rejection ends the session; a network blip or a
      // transient 5xx (gateway, deploy) does not.
      final status = e.response?.statusCode;
      if (status == 400 || status == 401 || status == 403) {
        await _expire();
      }
      return null;
    } catch (_) {
      // Malformed refresh response or storage failure: end the session.
      await _expire();
      return null;
    }
  }

  Future<void> _expire() async {
    try {
      await _tokens.clear();
    } catch (_) {
      // Storage failure must not break the request pipeline.
    }
    try {
      await _onSessionExpired();
    } catch (_) {}
  }
}
