import 'package:spenticals/core/config/app_config.dart';
import 'package:spenticals/core/config/app_environment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('log matrix across APP_ENV x override', () {
    const expected = <AppEnvironment, Map<String, bool>>{
      AppEnvironment.local: {
        '': true,
        'true': true,
        'false': false,
        'TRUE': true,
        'junk': true,
      },
      AppEnvironment.dev: {
        '': false,
        'true': true,
        'false': false,
        'junk': false,
      },
      AppEnvironment.staging: {
        '': false,
        'true': true,
        'false': false,
        'junk': false,
      },
      AppEnvironment.prod: {
        '': false,
        'true': false,
        'false': false,
        'TRUE': false,
      },
    };
    expected.forEach((env, row) {
      row.forEach((o, want) {
        expect(
          AppConfig.resolveNetworkLogs(override: o, environment: env),
          want,
          reason: '$env/"$o"',
        );
      });
    });
  });

  test('fromName maps known names; unknown fails closed to prod', () {
    for (final e in AppEnvironment.values) {
      expect(AppEnvironment.fromName(e.name), e);
    }
    expect(AppEnvironment.fromName('production'), AppEnvironment.prod);
    expect(AppEnvironment.fromName('prd'), AppEnvironment.prod);
    expect(
      AppConfig.resolveNetworkLogs(
        override: '',
        environment: AppEnvironment.fromName('prd'),
      ),
      isFalse,
    );
  });

  test('base URL: whitespace override ignored, override trimmed', () {
    expect(AppConfig.resolveBaseUrl(override: '  ', isAndroid: true),
        AppConfig.androidEmulatorBaseUrl);
    expect(AppConfig.resolveBaseUrl(override: ' http://h:1 ', isAndroid: false),
        'http://h:1');
  });

  test('fromEnvironment with no defines: local, logs on, localhost', () {
    final c = AppConfig.fromEnvironment();
    expect(c.environment, AppEnvironment.local);
    expect(c.enableNetworkLogs, isTrue);
    // flutter test runs with the Android default target platform.
    expect(c.apiBaseUrl, AppConfig.androidEmulatorBaseUrl);
    expect(c.isProduction, isFalse);
  });
}
