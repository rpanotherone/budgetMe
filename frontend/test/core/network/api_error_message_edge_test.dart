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
  test('blank backend message falls back to type mapping', () {
    expect(
      apiErrorMessage(_dioError(DioExceptionType.connectionTimeout,
          data: <String, dynamic>{'message': '   '})),
      'The server took too long to respond. Please try again.',
    );
  });

  test('non-map body ignored; cancel and badCertificate mapped', () {
    expect(
      apiErrorMessage(_dioError(DioExceptionType.badResponse, data: 'oops')),
      'Something went wrong. Please try again.',
    );
    expect(apiErrorMessage(_dioError(DioExceptionType.cancel)),
        'The request was cancelled.');
    expect(apiErrorMessage(_dioError(DioExceptionType.badCertificate)),
        'Could not verify the server connection.');
  });

  test('message trimmed; password range wording normalised', () {
    expect(
      apiErrorMessage(_dioError(DioExceptionType.badResponse,
          data: <String, dynamic>{'message': '  Bad creds  '})),
      'Bad creds',
    );
    expect(
      apiErrorMessage(_dioError(DioExceptionType.badResponse,
          data: <String, dynamic>{
            'message': 'Password must be between 8 and 100 chars'
          })),
      'Password must be between 8 and 100 characters.',
    );
  });

  test('non-Dio errors use toString; blank string falls back', () {
    expect(apiErrorMessage(StateError('boom')), 'Bad state: boom');
    expect(apiErrorMessage('   '), 'Something went wrong. Please try again.');
  });
}
