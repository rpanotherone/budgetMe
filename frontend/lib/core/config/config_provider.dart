import 'package:spenticals/core/config/app_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<AppConfig> appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);
