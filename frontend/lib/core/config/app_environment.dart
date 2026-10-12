import 'package:flutter/foundation.dart';

enum AppEnvironment {
  local,
  dev,
  staging,
  prod;

  static AppEnvironment fromName(String value) {
    return AppEnvironment.values.firstWhere(
      (environment) => environment.name == value,
      orElse: () {
        // Fail closed: a typo (`production`, `prd`) must not enable local
        // behaviour such as network logs.
        assert(() {
          debugPrint(
            'WARNING: unknown APP_ENV "$value"; treating it as prod.',
          );
          return true;
        }());
        return AppEnvironment.prod;
      },
    );
  }
}
