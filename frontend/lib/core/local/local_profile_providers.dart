import 'dart:convert';

import 'package:spenticals/core/push/push_service.dart';
import 'package:spenticals/features/notifications/data/notification_settings_repository.dart';
import 'package:spenticals/core/offline/offline_providers.dart';
import 'package:spenticals/core/local/backup/backup_models.dart';
import 'package:spenticals/core/security/biometric_service.dart';
import 'package:spenticals/core/security/biometric_vault.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:spenticals/core/local/backup/backup_service.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/local/profiles/open_database.dart';
import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/online/online_gateway.dart';
import 'package:spenticals/core/online/profile_export.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:dio/dio.dart';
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
  try {
    await ref.read(localAuthControllerProvider).purgeUpgradedData();
  } catch (_) {
    // Clearing an old safety copy must never stop the profile list from showing.
  }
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
    BiometricService? biometric,
    BiometricVault? biometricVault,
  })  : _store = lockoutStore ?? MemoryLockoutStore(),
        _biometric = biometric,
        _vault = biometricVault ?? MemoryBiometricVault(),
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
  final BiometricService? _biometric;
  final BiometricVault _vault;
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
  /// An online profile also needs the server: [ProfileException] without a connection, [SignInRequiredException]
  /// when its session has ended.
  Future<void> unlock(LocalProfile profile, String pin) async {
    await _checkPin(profile.id, pin);
    if (profile.online) {
      UserProfile user;
      try {
        user = await _gateway(profile.id).currentUser();
      } on DioException catch (e) {
        if (e.response != null) {
          throw ProfileException('The server could not open this account just now. Try again in a moment.');
        }
        // No connection: the PIN is right, so open what is already on this phone.
        final saved = await _remembered(profile.id);
        if (saved is! Map<String, dynamic>) {
          throw const ProfileException(
              'No connection. Open this profile once with the internet, then it also works without it.');
        }
        openOnline(profile.id, UserProfile.fromJson(saved));
        return;
      }
      await _remember(profile.id, user);
      openOnline(profile.id, user);
      return;
    }
    final db = await _open(profile.id);
    _ref.read(activeLocalSessionProvider.notifier).activate(
        LocalSession(identity: profile.identity, database: db));
  }

  OnlineGateway _gateway(String profileId) => _ref.read(onlineGatewayProvider)(profileId);

  /// Opens an online profile whose account is already signed in (after the PIN, or a fresh email code).
  void openOnline(String profileId, UserProfile user) => _ref
      .read(activeOnlineSessionProvider.notifier)
      .activate(OnlineSession(profileId: profileId, user: user));

  /// Name and PIN checks of a new profile, made before any email is sent.
  Future<void> validateNew(String name, String pin) async =>
      (await _registry).validateNew(displayName: name, pin: pin);

  /// Saves an online profile once its account is signed in under [profileId], and opens it.
  Future<void> createOnline({
    required String profileId,
    required String name,
    required String pin,
    required UserProfile user,
  }) async {
    await (await _registry)
        .create(id: profileId, displayName: name, pin: pin, online: true, email: user.email);
    await _remember(profileId, user);
    openOnline(profileId, user);
  }

  /// The id of the unlocked profile, offline or online.
  String get openProfileId {
    final id = _ref.read(activeOnlineSessionProvider)?.profileId ??
        _ref.read(activeLocalSessionProvider)?.identity.userId;
    if (id == null) throw const ProfileException('No profile is open');
    return id;
  }

  /// Checks the open profile's PIN, with the same lockout as unlocking.
  Future<void> confirmPin(String pin) => _checkPin(openProfileId, pin);

  /// What upgrading the open offline profile would upload.
  Future<ExportCounts> exportCounts() async =>
      countsOf(await exportProfile(_requireSession().database));

  /// Uploads the open offline profile to the account signed in under its id, then turns it into an online profile.
  /// Nothing changes on this phone unless the server confirmed the upload. The old data file is kept for
  /// [keepUpgradedData] as a safety copy.
  Future<void> upgradeToOnline(UserProfile user) async {
    final s = _requireSession();
    final id = s.identity.userId;
    await _gateway(id).upload(await exportProfile(s.database));
    await (await _registry).markUpgraded(id, user.email);
    await _remember(id, user);
    final local = _ref.read(activeLocalSessionProvider.notifier);
    openOnline(id, user);
    await local.deactivate();
  }

  static const Duration keepUpgradedData = Duration(days: 30);

  /// Deletes the safety copies of profiles upgraded long enough ago.
  Future<void> purgeUpgradedData() async {
    final registry = await _registry;
    for (final p in await registry.list()) {
      final at = p.upgradedAt;
      if (at != null && _clock().difference(at) >= keepUpgradedData) {
        await _deleteFiles(p.id);
        await registry.clearUpgraded(p.id);
      }
    }
  }

  /// Takes the open online profile off this phone. The account and its data stay on the server.
  Future<void> removeOnlineProfile(String pin) async {
    final id = openProfileId;
    await _checkPin(id, pin);
    await _removePushDevice();
    await _gateway(id).signOut();
    await _forget(id);
  }

  /// Deletes the server account of the open online profile and removes the profile from this phone.
  Future<void> deleteAccount(String pin, String password) async {
    final id = openProfileId;
    await _checkPin(id, pin);
    await _gateway(id).deleteAccount(password);
    await _forget(id);
  }

  /// Who the account is, kept so the profile also opens without a connection. Never stops opening it.
  Future<void> _remember(String id, UserProfile user) async {
    try {
      await _ref.read(offlineCacheProvider).save(id, 'user', user.toJson());
    } catch (_) {
      // Only offline opening is lost, until the next time with a connection.
    }
  }

  Future<Object?> _remembered(String id) async {
    try {
      return await _ref.read(offlineCacheProvider).read(id, 'user');
    } catch (_) {
      return null;
    }
  }

  Future<void> _removePushDevice() async {
    try {
      final token = await _ref.read(pushServiceProvider).token();
      if (token != null) await _ref.read(notificationSettingsRepositoryProvider).removeDevice(token);
    } catch (_) {
      // Best effort: the profile leaves the phone either way.
    }
  }

  Future<void> _forget(String id) async {
    await _vault.remove(id);
    await (await _registry).remove(id);
    await _deleteFiles(id);
    try {
      await _ref.read(offlineCacheProvider).clear(id);
    } catch (_) {
      // The profile is gone either way; nothing can open what is left.
    }
    _ref.read(activeOnlineSessionProvider.notifier).deactivate();
  }

  LocalSession _requireSession() {
    final s = _ref.read(activeLocalSessionProvider);
    if (s == null) throw const ProfileException('No profile is open');
    return s;
  }

  /// Changes the open profile's PIN (the old PIN is checked with the same lockout as unlocking).
  Future<void> changePin(String oldPin, String newPin) async {
    final id = openProfileId;
    await _checkPin(id, oldPin);
    await (await _registry).changePin(id, oldPin, newPin);
    // Keep biometric unlock working: it must present the NEW pin from now on.
    if (await _vault.has(id)) {
      await _vault.save(id, newPin);
    }
  }

  // ---- biometric unlock (a shortcut for typing the PIN, never a bypass: see BiometricVault) ----

  /// True when this device can do fingerprint / face unlock (hardware present and something enrolled).
  Future<bool> biometricSupported() async => await _biometric?.isAvailable() ?? false;

  /// True when this profile turned biometric unlock on and the device still supports it.
  Future<bool> biometricEnabledFor(String profileId) async =>
      await biometricSupported() && await _vault.has(profileId);

  /// Turns biometric unlock on for the open profile. The PIN is checked first (same lockout as unlocking) and the person
  /// must pass one biometric prompt, so a stranger holding an unlocked phone cannot enrol their own finger silently.
  /// Returns false when the prompt was cancelled or failed (nothing is stored then).
  Future<bool> enableBiometric(String pin) async {
    final id = openProfileId;
    final bio = _biometric;
    if (bio == null || !await bio.isAvailable()) {
      throw const ProfileException('Biometric unlock is not available on this device');
    }
    await _checkPin(id, pin);
    if (!await bio.authenticate('Confirm to turn on biometric unlock')) return false;
    await _vault.save(id, pin);
    return true;
  }

  /// Turns biometric unlock off for the open profile.
  Future<void> disableBiometric() => _vault.remove(openProfileId);

  /// Unlocks [profile] with the device biometrics. Returns true when unlocked, false when the prompt was cancelled or
  /// failed (the caller falls back to the PIN field). The stored PIN still goes through the normal wrong-PIN lockout,
  /// so [PinLockedException] can be thrown. If the stored PIN no longer matches, biometric unlock is switched off and a
  /// [ProfileException] asks for the PIN.
  Future<bool> unlockWithBiometric(LocalProfile profile) async {
    final bio = _biometric;
    if (bio == null || !await biometricEnabledFor(profile.id)) return false;
    if (!await bio.authenticate('Unlock Spenticals')) return false;
    final pin = await _vault.read(profile.id);
    if (pin == null) return false;
    try {
      await unlock(profile, pin);
      return true;
    } on ProfileException {
      await _vault.remove(profile.id);
      throw const ProfileException('Biometric unlock was reset. Enter your PIN.');
    }
  }

  /// The stored PIN after a biometric check, for screens that ask for the PIN. Null when biometrics are off, cancelled
  /// or failed. Whoever receives it still runs the normal PIN check.
  Future<String?> pinFromBiometric(String profileId) async {
    final bio = _biometric;
    if (bio == null || !await biometricEnabledFor(profileId)) return null;
    if (!await bio.authenticate('Confirm it is you')) return null;
    return _vault.read(profileId);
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
    await _vault.remove(id);
    await (await _registry).remove(id);
    await _deleteFiles(id);
  }

  /// Creates a profile and signs straight into it.
  Future<void> createAndUnlock(String name, String pin) async {
    final registry = await _registry;
    final profile = await registry.create(displayName: name, pin: pin);
    await unlock(profile, pin);
  }

  Future<void> lock() async {
    final online = _ref.read(activeOnlineSessionProvider.notifier);
    final local = _ref.read(activeLocalSessionProvider.notifier);
    online.deactivate();
    await local.deactivate();
  }
}

final Provider<LocalAuthController> localAuthControllerProvider =
    Provider<LocalAuthController>((ref) => LocalAuthController(ref,
        lockoutStore: SecureLockoutStore(ref.watch(secureStorageProvider)),
        biometric: ref.watch(biometricServiceProvider),
        biometricVault: SecureBiometricVault(ref.watch(secureStorageProvider))));
