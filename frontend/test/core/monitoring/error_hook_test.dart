import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/core/monitoring/error_hook.dart';

void main() {
  test('uncaught errors reach the reporter and the usual handler, even if the reporter throws', () {
    final flutterBefore = FlutterError.onError;
    final platformBefore = PlatformDispatcher.instance.onError;
    final reportBefore = reportError;
    final seen = <Object>[];
    var usual = 0;
    addTearDown(() {
      FlutterError.onError = flutterBefore;
      PlatformDispatcher.instance.onError = platformBefore;
      reportError = reportBefore;
    });
    FlutterError.onError = (_) => usual++;
    reportError = (error, _) {
      seen.add(error);
      throw StateError('tracker down');
    };

    installErrorHook();
    FlutterError.onError!(const FlutterErrorDetails(exception: 'a'));
    PlatformDispatcher.instance.onError!('b', StackTrace.empty);

    expect(seen, <Object>['a', 'b']);
    expect(usual, 1);
  });
}
