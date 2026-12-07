import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Holds each profile's PIN in the platform keystore (iOS Keychain / Android Keystore) once the person turned
/// biometric unlock on. It is only read after a successful biometric prompt, then goes through the normal PIN check
/// and wrong-PIN lockout, so biometrics are a shortcut for typing the PIN, never a way around it.
abstract class BiometricVault {
  Future<bool> has(String profileId);
  Future<String?> read(String profileId);
  Future<void> save(String profileId, String pin);
  Future<void> remove(String profileId);
}

class MemoryBiometricVault implements BiometricVault {
  final Map<String, String> _pins = <String, String>{};

  @override
  Future<bool> has(String profileId) async => _pins.containsKey(profileId);

  @override
  Future<String?> read(String profileId) async => _pins[profileId];

  @override
  Future<void> save(String profileId, String pin) async => _pins[profileId] = pin;

  @override
  Future<void> remove(String profileId) async => _pins.remove(profileId);
}

class SecureBiometricVault implements BiometricVault {
  SecureBiometricVault(this._storage);

  final FlutterSecureStorage _storage;

  static String _key(String profileId) => 'bio_pin_v1_$profileId';

  @override
  Future<bool> has(String profileId) async {
    try {
      return (await _storage.read(key: _key(profileId)))?.isNotEmpty ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> read(String profileId) async {
    try {
      return await _storage.read(key: _key(profileId));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(String profileId, String pin) =>
      _storage.write(key: _key(profileId), value: pin);

  @override
  Future<void> remove(String profileId) async {
    try {
      await _storage.delete(key: _key(profileId));
    } catch (_) {
      // best effort: a leftover entry is harmless (it is re-validated against the real PIN on every use)
    }
  }
}
