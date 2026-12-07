import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final Provider<OnboardingStorage> onboardingStorageProvider =
    Provider<OnboardingStorage>(
  (Ref ref) => OnboardingStorage(ref.watch(secureStorageProvider)),
);

class OnboardingStorage {
  const OnboardingStorage(this._storage);

  static const String _seenKey = 'onboarding_seen';

  final FlutterSecureStorage _storage;

  Future<bool> hasSeenOnboarding() async {
    final String? value = await _storage.read(key: _seenKey);
    return value == 'true';
  }

  Future<void> markSeen() {
    return _storage.write(key: _seenKey, value: 'true');
  }
}
