import 'package:spenticals/core/config/config_provider.dart';
import 'package:spenticals/core/network/auth_interceptor.dart';
import 'package:spenticals/core/network/redacting_log_interceptor.dart';
import 'package:spenticals/core/security/token_store.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<Dio> dioProvider = Provider<Dio>((ref) {
  final config = ref.watch(appConfigProvider);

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
      tokens: ref.watch(tokenStoreProvider),
      // Read lazily to avoid a provider cycle (session -> repo -> dio).
      onSessionExpired: () => ref
          .read(authSessionControllerProvider.notifier)
          .handleSessionExpired(),
    ),
  );

  // Never in release builds, whatever the config says (bodies contain PII).
  if (config.enableNetworkLogs && !kReleaseMode) {
    dio.interceptors.add(RedactingLogInterceptor());
    refreshDio.interceptors.add(RedactingLogInterceptor());
  }

  return dio;
});
