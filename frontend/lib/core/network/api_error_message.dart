import 'package:spenticals/core/network/api_response.dart';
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

  if (lower == 'invalid username or password') {
    return 'Invalid email, phone or password.';
  }

  final mapped = _fieldMessage(normalized);
  if (mapped != null) {
    return mapped;
  }

  return normalized;
}

const Map<String, String> _fieldLabels = <String, String>{
  'fullname': 'Full name',
  'phone': 'Phone number',
  'locale': 'Locale',
  'preferredcurrency': 'Currency',
};

/// Maps Bean Validation style messages ("fullName must not be blank", "phone size must be between 0 and 20")
/// to a sentence for the user. Returns null when the message does not look like one.
String? _fieldMessage(String message) {
  final match = RegExp(r'^(\w+) (.+)$').firstMatch(message);
  if (match == null) return null;
  final label = _fieldLabels[match.group(1)!.toLowerCase()];
  if (label == null) return null;
  final rest = match.group(2)!.toLowerCase();
  if (rest == 'must not be blank' || rest == 'must not be empty') {
    return '$label can\'t be blank.';
  }
  final size = RegExp(r'size must be between (\d+) and (\d+)').firstMatch(rest);
  if (size != null) {
    final min = int.parse(size.group(1)!);
    final max = size.group(2)!;
    return min <= 1
        ? '$label must be at most $max characters.'
        : '$label must be between $min and $max characters.';
  }
  if (rest == 'must be a well-formed email address') {
    return 'Enter a valid email address.';
  }
  return null;
}

/// Seconds to wait from a 429 response's `Retry-After` header (delta-seconds form), or null when the error is not a
/// 429 or the header is missing/invalid. Always >= 1 when present.
int? retryAfterSeconds(Object? error) {
  if (error is! DioException || error.response?.statusCode != 429) {
    return null;
  }
  final raw = error.response?.headers.value('retry-after')?.trim();
  if (raw == null) {
    return null;
  }
  // Delta-seconds ("891"); tolerate "891.4" (round up) so a decimal never falls back to the default.
  var seconds = int.tryParse(raw);
  if (seconds == null) {
    final d = double.tryParse(raw);
    if (d == null || d.isNaN || d.isInfinite) return null;
    seconds = d.ceil();
  }
  return seconds < 1 ? 1 : seconds;
}

bool isTooManyRequests(Object? error) =>
    error is DioException && error.response?.statusCode == 429;
