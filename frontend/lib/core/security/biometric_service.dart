import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// Fingerprint / face unlock supplied by the device. Abstract so tests (and platforms without support) can fake it.
abstract class BiometricService {
  /// True when the device has biometrics enrolled and the OS can show its prompt.
  Future<bool> isAvailable();

  /// Shows the system prompt. Returns true only on a successful match; false if the user cancels, the match fails, or
  /// the OS refuses (locked out, nothing enrolled). Never throws.
  Future<bool> authenticate(String reason);
}

/// The real implementation on top of `local_auth` (Face ID / Touch ID on iOS, BiometricPrompt on Android).
/// `biometricOnly` keeps the device passcode out of it: the app's own PIN is the fallback, not the phone's.
class LocalAuthBiometricService implements BiometricService {
  LocalAuthBiometricService([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}

final Provider<BiometricService> biometricServiceProvider =
    Provider<BiometricService>((ref) => LocalAuthBiometricService());
