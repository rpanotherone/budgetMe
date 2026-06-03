enum AppEnvironment {
  local,
  dev,
  staging,
  prod;

  static AppEnvironment fromName(String value) {
    return AppEnvironment.values.firstWhere(
      (environment) => environment.name == value,
      orElse: () => AppEnvironment.local,
    );
  }
}
