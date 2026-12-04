import 'dart:convert';

import 'package:budgetme/core/local/backup/backup_models.dart';
import 'package:budgetme/core/security/secure_storage_provider.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:budgetme/core/local/backup/backup_service.dart';
import 'package:budgetme/core/local/db/app_database.dart';
import 'package:budgetme/core/local/local_providers.dart';
import 'package:budgetme/core/local/profiles/open_database.dart';
import 'package:budgetme/core/local/profiles/profile_registry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The registry of local profiles (opened lazily; tests override it with an in-memory registry).
final FutureProvider<ProfileRegistry> profileRegistryProvider =
    FutureProvider<ProfileRegistry>((ref) async {
  final db = await openRegistryDatabase();
  ref.onDispose(db.close);
  return ProfileRegistry(db);
});

/// The profiles shown on the picker.
final AutoDisposeFutureProvider<List<LocalProfile>> localProfilesProvider =
    FutureProvider.autoDispose<List<LocalProfile>>((ref) async {
  final registry = await ref.watch(profileRegistryProvider.future);
  return registry.list();
});

/// Thrown by [LocalAuthController.unlock] when too many wrong PINs were entered.
class PinLockedException implements Exception {
  const PinLockedException(this.retryAfter);

  final Duration retryAfter;

  @override
  String toString() =>
      'Too many wrong PINs. Try again in ${retryAfter.inSeconds + 1} seconds.';
}

/// Where wrong-PIN counters live. Memory alone would let a restart of the app reset them, so the app uses
/// [SecureLockoutStore].
abstract class LockoutStore {
  Future<Map<String, Object?>> load();
  Future<void> save(Map<String, Object?> state);
}

class MemoryLockoutStore implements LockoutStore {
  Map<String, Object?> _state = <String, Object?>{};

  @override
  Future<Map<String, Object?>> load() async => _state;

  @override
  Future<void> save(Map<String, Object?> state) async => _state = state;
}

/// Keeps the counters in the platform's secure storage so killing and reopening the app does not reset them.
class SecureLockoutStore implements LockoutStore {
  SecureLockoutStore(this._storage);

  static const String _key = 'pin_lockout_v1';
  final FlutterSecureStorage _storage;

  @override
  Future<Map<String, Object?>> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null || raw.isEmpty) return <String, Object?>{};
      return Map<String, Object?>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return <String, Object?>{};
    }
  }

  @override
  Future<void> save(Map<String, Object?> state) async {
    try {
      await _storage.write(key: _key, value: jsonEncode(state));
    } catch (_) {
      // A storage failure must not block unlocking; the in-memory counters still apply.
    }
  }
}

/// Unlocks, creates and locks local profiles. Failed PINs are counted per profile (persisted): after
/// [freeAttempts] wrong tries the profile locks for 30 s, doubling each further failure (max 15 min).
class LocalAuthController {
  LocalAuthController(
    this._ref, {
    DateTime Function()? clock,
    Future<AppDatabase> Function(String profileId)? openDatabase,
    BackupService? backup,
    Future<void> Function(String profileId)? deleteFiles,
    LockoutStore? lockoutStore,
  })  : _store = lockoutStore ?? MemoryLockoutStore(),
        _clock = clock ?? DateTime.now,
        _open = openDatabase ?? openProfileDatabase,
        _backup = backup ?? BackupService(),
        _deleteFiles = deleteFiles ?? deleteProfileDatabase;

  static const int freeAttempts = 5;

  final Ref _ref;
  final DateTime Function() _clock;
  final Future<AppDatabase> Function(String profileId) _open;
  final BackupService _backup;
  final Future<void> Function(String profileId) _deleteFiles;
  final LockoutStore _store;
  final Map<String, int> _failures = <String, int>{};
  final Map<String, DateTime> _lockedUntil = <String, DateTime>{};
  bool _loaded = false;

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    final state = await _store.load();
    state.forEach((id, v) {
      if (v is Map) {
        final n = v['n'];
        final until = v['until'];
        if (n is int) _failures[id] = n;
        if (until is int) {
          _lockedUntil[id] = DateTime.fromMillisecondsSinceEpoch(until);
        }
      }
    });
  }

  Future<void> _persist() => _store.save(<String, Object?>{
        for (final id in <String>{..._failures.keys, ..._lockedUntil.keys})
          id: <String, Object?>{
            'n': _failures[id] ?? 0,
            if (_lockedUntil[id] != null)
              'until': _lockedUntil[id]!.millisecondsSinceEpoch,
          },
      });

  Future<ProfileRegistry> get _registry =>
      _ref.read(profileRegistryProvider.future);

  /// Checks a PIN with the lockout rule. Returns normally when right; throws [PinLockedException] while locked and
  /// [ProfileException] on a wrong PIN.
  Future<void> _checkPin(String profileId, String pin) async {
    await _ensureLoaded();
    final until = _lockedUntil[profileId];
    final now = _clock();
    if (until != null && until.isAfter(now)) {
      throw PinLockedException(until.difference(now));
    }
    final registry = await _registry;
    if (!await registry.verifyPin(profileId, pin)) {
      final n = (_failures[profileId] ?? 0) + 1;
      _failures[profileId] = n;
      if (n >= freeAttempts) {
        final secs = (30 << (n - freeAttempts).clamp(0, 5)).clamp(30, 900);
        _lockedUntil[profileId] = now.add(Duration(seconds: secs));
        await _persist();
        throw PinLockedException(Duration(seconds: secs));
      }
      await _persist();
      throw const ProfileException('Wrong PIN');
    }
    final hadState = _failures.remove(profileId) != null;
    if (_lockedUntil.remove(profileId) != null || hadState) await _persist();
  }

  /// Returns normally when unlocked; throws [PinLockedException] while locked and [ProfileException] on a wrong PIN.
  Future<void> unlock(LocalProfile profile, String pin) async {
    await _checkPin(profile.id, pin);
    final db = await _open(profile.id);
    _ref.read(activeLocalSessionProvider.notifier).activate(
        LocalSession(identity: profile.identity, database: db));
  }

  LocalSession _requireSession() {
    final s = _ref.read(activeLocalSessionProvider);
    if (s == null) throw const ProfileException('No profile is open');
    return s;
  }

  /// Changes the open profile's PIN (the old PIN is checked with the same lockout as unlocking).
  Future<void> changePin(String oldPin, String newPin) async {
    final s = _requireSession();
    await _checkPin(s.identity.userId, oldPin);
    await (await _registry).changePin(s.identity.userId, oldPin, newPin);
  }

  /// Writes a backup of the open profile and returns the file to share.
  Future<BackupFile> createBackup() {
    final s = _requireSession();
    return _backup.createBackup(s.database, s.identity.userName);
  }

  /// Reads a backup file's contents (throws [BackupException] when it cannot be restored).
  Future<BackupInfo> inspectBackup(String path) => _backup.inspect(path);

  /// Replaces the open profile's data with the backup after checking the PIN. The previous data stays next to the
  /// database file as `data.sqlite.before-restore` until the next restore.
  Future<void> restoreBackup(String path, String pin) async {
    final s = _requireSession();
    await _backup.inspect(path);
    await _checkPin(s.identity.userId, pin);
    await s.database.close();
    await _backup.replaceProfileFile(s.identity.userId, path);
    final db = await _open(s.identity.userId);
    _ref.read(activeLocalSessionProvider.notifier)
        .activate(LocalSession(identity: s.identity, database: db));
  }

  /// Deletes the open profile and all its data after checking the PIN, then signs out.
  Future<void> deleteProfile(String pin) async {
    final s = _requireSession();
    await _checkPin(s.identity.userId, pin);
    final id = s.identity.userId;
    await _ref.read(activeLocalSessionProvider.notifier).deactivate();
    await (await _registry).remove(id);
    await _deleteFiles(id);
  }

  /// Creates a profile and signs straight into it.
  Future<void> createAndUnlock(String name, String pin) async {
    final registry = await _registry;
    final profile = await registry.create(displayName: name, pin: pin);
    await unlock(profile, pin);
  }

  Future<void> lock() => _ref.read(activeLocalSessionProvider.notifier).deactivate();
}

final Provider<LocalAuthController> localAuthControllerProvider =
    Provider<LocalAuthController>((ref) => LocalAuthController(ref,
        lockoutStore: SecureLockoutStore(ref.watch(secureStorageProvider))));
