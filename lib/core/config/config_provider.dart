import 'package:budgetme/core/config/app_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<AppConfig> appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);
