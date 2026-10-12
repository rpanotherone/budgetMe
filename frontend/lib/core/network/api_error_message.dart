import 'package:budgetme/core/network/api_response.dart';
import 'package:dio/dio.dart';

String apiErrorMessage(Object? error) {
  if (error is DioException) {
    final message = _messageFromResponse(error.response?.data);
    if (message != null) {
      return _friendlyMessage(message);
    }

    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'The server took too long to respond. Please try again.',
      DioExceptionType.connectionError =>
        'Could not connect to the server. Check your internet connection.',
      DioExceptionType.badCertificate =>
        'Could not verify the server connection.',
      DioExceptionType.cancel => 'The request was cancelled.',
      _ => 'Something went wrong. Please try again.',
    };
  }

  if (error is ApiFormatException) {
    return error.message;
  }

  final rawMessage = error?.toString().trim();
  if (rawMessage == null || rawMessage.isEmpty) {
    return 'Something went wrong. Please try again.';
  }

  return _friendlyMessage(rawMessage);
}

String? _messageFromResponse(Object? data) {
  if (data is Map<String, dynamic>) {
    final message = data['message'];
    if (message is String && message.trim().isNotEmpty) {
      return message.trim();
    }
  }
  return null;
}

String _friendlyMessage(String message) {
  final normalized = message.trim();
  final lower = normalized.toLowerCase();

  if (lower == 'password size must be between 8 and 100') {
    return 'Password must be between 8 and 100 characters.';
  }
  if (lower.contains('password') && lower.contains('between 8 and 100')) {
    return 'Password must be between 8 and 100 characters.';
  }

  return normalized;
}
