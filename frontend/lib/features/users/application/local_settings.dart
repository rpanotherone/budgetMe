import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A boolean preference kept on this device (secure storage; falls back to in-memory when storage is unavailable,
/// e.g. in tests). Keyed by name: `ref.watch(localToggleProvider('biometric_login'))`.
final localToggleProvider =
    NotifierProvider.family<LocalToggle, bool, String>(LocalToggle.new);

class LocalToggle extends FamilyNotifier<bool, String> {
  bool _disposed = false;
  bool _userSet = false;

  String get _key => 'pref_$arg';

  @override
  bool build(String arg) {
    ref.onDispose(() => _disposed = true);
    _load();
    return false;
  }

  Future<void> _load() async {
    try {
      final v = await ref.read(secureStorageProvider).read(key: _key);
      if (!_disposed && !_userSet && v != null) {
        state = v == 'true';
      }
    } catch (_) {
      // storage unavailable: stay in memory
    }
  }

  Future<void> set(bool value) async {
    _userSet = true;
    state = value;
    try {
      await ref.read(secureStorageProvider).write(key: _key, value: '$value');
    } catch (_) {
      // storage unavailable: keep the in-memory value
    }
  }
}
