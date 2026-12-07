import 'package:spenticals/core/config/app_environment.dart';
import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig({
    required this.environment,
    required this.apiBaseUrl,
    required this.connectTimeout,
    required this.receiveTimeout,
    required this.enableNetworkLogs,
  });

  factory AppConfig.fromEnvironment() {
    const String environmentName = String.fromEnvironment(
      'APP_ENV',
      defaultValue: 'local',
    );
    const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');
    const int connectTimeoutMs = int.fromEnvironment(
      'API_CONNECT_TIMEOUT_MS',
      defaultValue: 15000,
    );
    const int receiveTimeoutMs = int.fromEnvironment(
      'API_RECEIVE_TIMEOUT_MS',
      defaultValue: 15000,
    );
    const String networkLogs = String.fromEnvironment('ENABLE_NETWORK_LOGS');

    final environment = AppEnvironment.fromName(environmentName);
    return AppConfig(
      environment: environment,
      apiBaseUrl: resolveBaseUrl(
        override: apiBaseUrl,
        isAndroid: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
      ),
      connectTimeout: Duration(milliseconds: connectTimeoutMs),
      receiveTimeout: Duration(milliseconds: receiveTimeoutMs),
      enableNetworkLogs: resolveNetworkLogs(
        override: networkLogs,
        environment: environment,
      ),
    );
  }

  static const String androidEmulatorBaseUrl = 'http://10.0.2.2:8080';
  static const String defaultBaseUrl = 'http://localhost:8080';

  /// An explicit `API_BASE_URL` always wins; otherwise the default depends on
  /// the platform (the Android emulator reaches the host via 10.0.2.2).
  static String resolveBaseUrl({
    required String override,
    required bool isAndroid,
  }) {
    if (override.trim().isNotEmpty) {
      return override.trim();
    }
    return isAndroid ? androidEmulatorBaseUrl : defaultBaseUrl;
  }

  /// Network logs default to on only in the local environment, and are never
  /// enabled in production or in release builds (kReleaseMode), even if explicitly requested.
  static bool resolveNetworkLogs({
    required String override,
    required AppEnvironment environment,
    bool isRelease = kReleaseMode,
  }) {
    if (isRelease || environment == AppEnvironment.prod) {
      return false;
    }
    final value = override.trim().toLowerCase();
    if (value == 'true') {
      return true;
    }
    if (value == 'false') {
      return false;
    }
    return environment == AppEnvironment.local;
  }

  final AppEnvironment environment;
  final String apiBaseUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final bool enableNetworkLogs;

  bool get isProduction => environment == AppEnvironment.prod;
}
