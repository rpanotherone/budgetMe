import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Salted PBKDF2-HMAC-SHA256 hashing of a profile PIN or password (package `cryptography`, no home-made crypto).
///
/// The stored text is self describing so the cost can be raised later without breaking old profiles:
/// `pbkdf2-sha256$<iterations>$<salt base64>$<hash base64>`. Verification re-derives with the stored parameters and
/// compares in constant time. The PIN is never stored or logged.
class PinHasher {
  const PinHasher({this.iterations = defaultIterations, Random? random})
      : _random = random;

  /// OWASP 2023 guidance for PBKDF2-HMAC-SHA256.
  static const int defaultIterations = 210000;
  static const int saltBytes = 16;
  static const int hashBits = 256;
  static const String scheme = 'pbkdf2-sha256';
  static const int minLength = 4;
  static const int maxLength = 64;

  final int iterations;
  final Random? _random;

  /// Null when [pin] is acceptable, otherwise the message to show.
  static String? validate(String pin) {
    if (pin.length < minLength) return 'Use at least $minLength characters';
    if (pin.length > maxLength) return 'Use at most $maxLength characters';
    return null;
  }

  Future<List<int>> _derive(String pin, List<int> salt, int iterations) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: hashBits,
    );
    final key = await pbkdf2.deriveKeyFromPassword(password: pin, nonce: salt);
    return key.extractBytes();
  }

  Future<String> hash(String pin) async {
    final rnd = _random ?? Random.secure();
    final salt = Uint8List.fromList(
        List<int>.generate(saltBytes, (_) => rnd.nextInt(256)));
    final h = await _derive(pin, salt, iterations);
    return '$scheme\$$iterations\$${base64.encode(salt)}\$${base64.encode(h)}';
  }

  Future<bool> verify(String pin, String stored) async {
    final parts = stored.split(r'$');
    if (parts.length != 4 || parts[0] != scheme) return false;
    final iter = int.tryParse(parts[1]);
    if (iter == null || iter < 1) return false;
    try {
      final salt = base64.decode(parts[2]);
      final expected = base64.decode(parts[3]);
      final actual = await _derive(pin, salt, iter);
      return _constantTimeEquals(actual, expected);
    } on FormatException {
      return false;
    }
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
