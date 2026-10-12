/// Thrown when a server response does not have the expected shape.
class ApiFormatException implements Exception {
  const ApiFormatException([
    this.message = 'Received an unexpected response from the server. '
        'Please try again.',
  ]);

  final String message;

  @override
  String toString() => message;
}

/// Extracts the `data` object from the `{ "data": {...} }` envelope.
Map<String, dynamic> unwrapData(Object? body) {
  if (body is Map<String, dynamic>) {
    final data = body['data'];
    if (data is Map<String, dynamic>) {
      return data;
    }
  }
  throw const ApiFormatException();
}

/// Runs [parse] and converts any shape/type error into [ApiFormatException].
T parseData<T>(Object? body, T Function(Map<String, dynamic> json) parse) {
  final data = unwrapData(body);
  try {
    return parse(data);
  } on TypeError {
    throw const ApiFormatException();
  } on FormatException {
    throw const ApiFormatException();
  }
}
