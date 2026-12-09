import 'package:flutter/foundation.dart';

/// Where uncaught errors go. The default only prints the type: no message, since messages can carry what someone
/// typed. To use a crash tracker, replace this function before [installErrorHook] runs; no vendor library is a
/// dependency of the app (and adding one means updating the privacy policy).
void Function(Object error, StackTrace? stack) reportError =
    (error, stack) => debugPrint('unexpected_error type=${error.runtimeType}');

/// Sends errors Flutter and the platform did not catch to [reportError]. The usual handling still happens.
void installErrorHook() {
  final flutterHandler = FlutterError.onError;
  FlutterError.onError = (details) {
    _safely(details.exception, details.stack);
    flutterHandler?.call(details);
  };
  final platformHandler = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    _safely(error, stack);
    return platformHandler?.call(error, stack) ?? false;
  };
}

/// A broken tracker must not cause a second error.
void _safely(Object error, StackTrace? stack) {
  try {
    reportError(error, stack);
  } catch (_) {}
}
