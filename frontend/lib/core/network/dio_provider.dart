import 'package:spenticals/core/config/app_config.dart';
import 'package:spenticals/core/config/config_provider.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/network/auth_interceptor.dart';
import 'package:spenticals/core/offline/cache_interceptor.dart';
import 'package:spenticals/core/offline/offline_providers.dart';
import 'package:spenticals/core/network/redacting_log_interceptor.dart';
import 'package:spenticals/core/security/token_store.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<Dio> dioProvider = Provider<Dio>((ref) {
  final profileId = ref.watch(activeOnlineSessionProvider.select((s) => s?.profileId));
  final client = buildApiClient(
    ref.watch(appConfigProvider),
    ref.watch(tokenStoreProvider),
    // Read lazily to avoid a provider cycle (session -> repo -> dio).
    onSessionExpired: () => ref
        .read(authSessionControllerProvider.notifier)
        .handleSessionExpired(),
  );
  if (profileId != null) {
    // After the auth interceptor: a refreshed request is cached like any other.
    client.interceptors.add(OfflineCacheInterceptor(
      cache: ref.watch(offlineCacheProvider),
      scope: profileId,
      onReachable: (reachable) => Future<void>.microtask(
          () => ref.read(serverReachableProvider.notifier).state = reachable),
    ));
  }
  return client;
});

/// An API client that signs requests with [tokens] and refreshes them on a 401.
Dio buildApiClient(
  AppConfig config,
  TokenStore tokens, {
  required Future<void> Function() onSessionExpired,
}) {
  BaseOptions options() => BaseOptions(
        baseUrl: config.apiBaseUrl,
        connectTimeout: config.connectTimeout,
        receiveTimeout: config.receiveTimeout,
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
      );

  final dio = Dio(options());
  // Separate client for the refresh call so it never hits AuthInterceptor.
  final refreshDio = Dio(options());

  dio.interceptors.add(
    AuthInterceptor(
      dio: dio,
      refreshDio: refreshDio,
      tokens: tokens,
      onSessionExpired: onSessionExpired,
    ),
  );

  // Never in release builds, whatever the config says (bodies contain PII).
  if (config.enableNetworkLogs && !kReleaseMode) {
    dio.interceptors.add(RedactingLogInterceptor());
    refreshDio.interceptors.add(RedactingLogInterceptor());
  }

  return dio;
}
