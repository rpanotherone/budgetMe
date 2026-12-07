import 'package:spenticals/core/config/app_config.dart';
import 'package:spenticals/core/config/app_environment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveBaseUrl', () {
    test('android defaults to the emulator host alias', () {
      expect(
        AppConfig.resolveBaseUrl(override: '', isAndroid: true),
        'http://10.0.2.2:8080',
      );
    });
    test('other platforms default to localhost', () {
      expect(
        AppConfig.resolveBaseUrl(override: '', isAndroid: false),
        'http://localhost:8080',
      );
    });
    test('API_BASE_URL override wins on every platform', () {
      for (final android in <bool>[true, false]) {
        expect(
          AppConfig.resolveBaseUrl(
            override: 'https://api.example.com',
            isAndroid: android,
          ),
          'https://api.example.com',
        );
      }
    });
  });

  group('resolveNetworkLogs', () {
    bool logs(String override, AppEnvironment e) =>
        AppConfig.resolveNetworkLogs(override: override, environment: e);

    test('defaults on only for local', () {
      expect(logs('', AppEnvironment.local), isTrue);
      expect(logs('', AppEnvironment.dev), isFalse);
      expect(logs('', AppEnvironment.staging), isFalse);
      expect(logs('', AppEnvironment.prod), isFalse);
    });
    test('never enabled in release builds, even when forced', () {
      for (final o in <String>['', 'true', 'false']) {
        for (final e in AppEnvironment.values) {
          expect(
            AppConfig.resolveNetworkLogs(
                override: o, environment: e, isRelease: true),
            isFalse,
          );
        }
      }
    });
    test('explicit flag is honoured except in prod', () {
      expect(logs('true', AppEnvironment.dev), isTrue);
      expect(logs('false', AppEnvironment.local), isFalse);
      expect(logs('true', AppEnvironment.prod), isFalse);
    });
  });
}
