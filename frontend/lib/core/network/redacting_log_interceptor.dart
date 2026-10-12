import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

const Set<String> _sensitiveKeys = <String>{
  'authorization',
  'password',
  'newpassword',
  'token',
  'accesstoken',
  'refreshtoken',
  'verificationtoken',
  'resettoken',
  'otp',
  'devotp',
  'devresettoken',
};

const String redactedValue = '***REDACTED***';

/// Returns a deep copy of [value] with sensitive fields masked.
Object? redactSensitive(Object? value) {
  if (value is Map) {
    return <String, Object?>{
      for (final entry in value.entries)
        '${entry.key}': _sensitiveKeys.contains('${entry.key}'.toLowerCase())
            ? redactedValue
            : redactSensitive(entry.value),
    };
  }
  if (value is List) {
    return value.map(redactSensitive).toList();
  }
  return value;
}

/// Request/response logger that never prints credentials or tokens.
class RedactingLogInterceptor extends Interceptor {
  RedactingLogInterceptor({void Function(String line)? sink})
      : _sink = sink ?? ((String line) => debugPrint(line));

  final void Function(String line) _sink;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _sink('--> ${options.method} ${options.uri}');
    _sink('headers: ${redactSensitive(options.headers)}');
    _sink('body: ${redactSensitive(options.data)}');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _sink('<-- ${response.statusCode} ${response.requestOptions.uri}');
    _sink('body: ${redactSensitive(response.data)}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _sink('<-- ERROR ${err.response?.statusCode} ${err.requestOptions.uri}');
    _sink('body: ${redactSensitive(err.response?.data)}');
    handler.next(err);
  }
}
