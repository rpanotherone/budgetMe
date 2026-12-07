import 'package:spenticals/core/network/api_error_message.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _dioError(DioExceptionType type, {Object? data}) {
  final RequestOptions options = RequestOptions(path: '/x');
  return DioException(
    requestOptions: options,
    type: type,
    response: data == null
        ? null
        : Response<Object?>(requestOptions: options, data: data),
  );
}

void main() {
  test('uses the backend message when present', () {
    final DioException error = _dioError(
      DioExceptionType.badResponse,
      data: <String, dynamic>{'message': 'Email already registered'},
    );
    expect(apiErrorMessage(error), 'Email already registered');
  });

  test('maps the backend password size message to a friendly one', () {
    final DioException error = _dioError(
      DioExceptionType.badResponse,
      data: <String, dynamic>{
        'message': 'password size must be between 8 and 100'
      },
    );
    expect(apiErrorMessage(error),
        'Password must be between 8 and 100 characters.');
  });

  test('maps connection and timeout errors', () {
    expect(
      apiErrorMessage(_dioError(DioExceptionType.connectionError)),
      'Could not connect to the server. Check your internet connection.',
    );
    expect(
      apiErrorMessage(_dioError(DioExceptionType.receiveTimeout)),
      'The server took too long to respond. Please try again.',
    );
  });

  test('falls back for unknown and null errors', () {
    expect(
      apiErrorMessage(_dioError(DioExceptionType.unknown)),
      'Something went wrong. Please try again.',
    );
    expect(apiErrorMessage(null), 'Something went wrong. Please try again.');
  });
}
